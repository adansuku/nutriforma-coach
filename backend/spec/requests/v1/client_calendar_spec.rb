# frozen_string_literal: true

require "rails_helper"

# NUTRI-048: the coach's calendar of a client over HTTP — apply, copy, move,
# engine draft, undo, operations, reapply and point edits.
RSpec.describe "V1 client calendar", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:organization) { create(:organization) }
  let(:coach) { create(:membership, organization: organization, role: "coach").user }
  let(:link) { create(:coach_client, :active, organization: organization, coach: coach) }
  let(:client) { link.client }
  let(:headers) { auth_header_for(coach) }
  let(:base) { "/v1/organizations/#{organization.id}/clients/#{link.id}/calendar" }
  let(:monday) { Date.new(2027, 1, 4) }

  def body
    response.parsed_body
  end

  def get_calendar(from: monday, to: monday + 6)
    get base, params: { from: from.to_s, to: to.to_s }, headers: headers
  end

  def apply(block, **options)
    post "#{base}/apply", params: { block_id: block.id, starts_on: monday.to_s, **options }, headers: headers, as: :json
  end

  def expect_calendar_error(code)
    expect(response).to have_http_status(:unprocessable_content)
    expect(body).to include("code" => code, "error" => I18n.t("errors.calendar.#{code}", locale: :es,
                                                                                         max_days: 364, max: 12,
                                                                                         sport: "x", recipes: "x"))
  end

  describe "acceptance: an 8-week program in one POST" do
    it "lays 8 weeks of dated sessions, seen by the coach and by the athlete, and undo reverts it" do
      week = training_week(organization, { 0 => session_block(organization, name: "Fuerza"),
                                           3 => session_block(organization, name: "Rodaje") })
      program = training_program(organization, Array.new(8) { week })

      apply(program)

      expect(response).to have_http_status(:created)
      expect(body["operation"]).to include("kind" => "apply", "block_id" => program.id, "undone" => false,
                                           "reapplicable" => true, "starts_on" => "2027-01-04")
      expect(body["report"]["counts"]).to include("sessions" => 16, "plans_created" => 8)

      get_calendar(to: monday + 55)
      days = body["days"]
      expect(days.size).to eq(56)
      expect(days.count { |day| day["sessions"].any? }).to eq(16)
      expect(days[0]["sessions"].first).to include("name" => "Fuerza", "origin" => "coach", "completed" => false,
                                                   "calendar_operation_id" => a_kind_of(String))
      expect(days[0]["sessions"].first["exercises"].first).to include("sets" => 3, "intensity" => "RPE 8",
                                                                      "metrics" => { "rpe" => 8 })
      expect(days[3]["sessions"].first["name"]).to eq("Rodaje")
      expect(body["undo_available"]).to be(true)

      travel_to(Time.utc(2027, 1, 13, 10)) do
        get "/v1/training-plans", headers: auth_header_for(client)
      end
      plans = body
      expect(plans.size).to eq(8)
      expect(plans.first).to include("starts_on" => "2027-01-11", "origin" => "coach")
      expect(plans.map { |plan| plan["starts_on"] }.drop(1))
        .to eq(%w[2027-01-04 2027-01-18 2027-01-25 2027-02-01 2027-02-08 2027-02-15 2027-02-22])

      post "#{base}/undo", headers: headers

      expect(response).to have_http_status(:ok)
      expect(body["operation"]).to include("undone" => true)
      expect(body["report"]["deleted"]).to include("sessions" => 16, "training_plans" => 8)
      expect(TrainingPlan.where(user_id: client.id)).to be_empty
      get_calendar
      expect(body["undo_available"]).to be(false)
    end
  end

  describe "GET calendar" do
    it "defaults to the current ISO week of the request's zone, with every day" do
      travel_to(Time.utc(2027, 1, 6, 23, 30)) do
        get base, headers: headers.merge("X-Time-Zone" => "Europe/Madrid")
      end

      expect(response).to have_http_status(:ok)
      expect(body).to include("from" => "2027-01-04", "to" => "2027-01-10", "undo_available" => false)
      expect(body["days"].map { |day| day["date"] }.first(2)).to eq(%w[2027-01-04 2027-01-05])
      expect(body["days"].first).to eq("date" => "2027-01-04", "sessions" => [], "meals" => [])
    end

    it "lists meals with recipe, own or profile time, servings and completion, ordered by time" do
      create(:profile, user: client, meal_times: { "dinner" => "20:00" })
      plan = create(:nutrition_plan, user: client, starts_on: monday)
      dinner = create(:meal, nutrition_plan: plan, day: 2, type: "dinner")
      lunch = create(:meal, nutrition_plan: plan, day: 2, type: "lunch", time: "13:15", servings: 1.5, notes: "n",
                            position: 1)
      create(:completion, user: client, kind: "meal", entity_id: lunch.id, plan_id: plan.id)

      get_calendar

      meals = body["days"][1]["meals"]
      expect(meals.map { |meal| meal["id"] }).to eq([ lunch.id, dinner.id ])
      expect(meals.first).to include("time" => "13:15", "servings" => 1.5, "notes" => "n", "completed" => true,
                                     "origin" => "engine", "date" => "2027-01-05",
                                     "recipe" => include("id" => lunch.recipe_id))
      expect(meals.last["time"]).to eq("20:00")
    end

    it "validates the range" do
      get_calendar(to: monday - 1)
      expect_calendar_error("until_before_start")

      get_calendar(to: monday + 92)
      expect(body["code"]).to eq("span_too_long")
      expect(body["error"]).to eq(I18n.t("errors.calendar.span_too_long", max_days: 92))

      get base, params: { from: "4/1/2027" }, headers: headers
      expect_calendar_error("invalid_dates")
    end

    it "answers 422 for a link that is not active" do
      invited = create(:coach_client, organization: organization, coach: coach)

      get "/v1/organizations/#{organization.id}/clients/#{invited.id}/calendar", headers: headers

      expect_calendar_error("client_not_active")
    end
  end

  describe "POST apply" do
    let(:block) { session_block(organization) }

    it "previews on a dry run without writing (200)" do
      plan = create(:training_plan, user: client, starts_on: monday)
      existing = create(:session, training_plan: plan, day: 1)

      apply(block, dry_run: true)

      expect(response).to have_http_status(:ok)
      expect(body).to include("dry_run" => true)
      expect(body).not_to have_key("operation")
      expect(body["report"]["conflicts"]).to eq([ { "date" => "2027-01-04", "meals" => [], "sessions" => [
        { "id" => existing.id, "type" => "strength", "name" => nil, "origin" => "engine", "completed" => false }
      ] } ])
      expect(Session.exists?(existing.id)).to be(true)
      expect(CalendarOperation.count).to eq(0)
    end

    it "applies with until, weekdays and append" do
      apply(block, until: (monday + 13).to_s, weekdays: [ 1, 3 ], mode: "append")

      expect(response).to have_http_status(:created)
      expect(dated_sessions(client).map(&:first)).to eq([ monday, monday + 2, monday + 7, monday + 9 ])
    end

    it "refuses a recipe with an allergen of the client with 422 and the blocked recipes" do
      create(:profile, user: client, allergies: %w[marisco])
      recipe = create(:recipe, name: "Paella")
      create(:recipe_food, recipe: recipe, food: create(:food, allergens: %w[marisco]))
      meal_block = recipe_block(organization, "nutrition_day", [ { recipe: recipe, meal_type: "lunch" } ])

      apply(meal_block)

      expect(response).to have_http_status(:unprocessable_content)
      expect(body["code"]).to eq("allergen_conflict")
      expect(body["error"]).to include("Paella")
      expect(body["details"]["blocked"]).to eq([ { "code" => "allergen_conflict", "recipe_id" => recipe.id,
                                                   "recipe_name" => "Paella", "allergens" => %w[marisco],
                                                   "message" => I18n.t("calendar.blocked.allergen_conflict",
                                                                       recipe: "Paella", allergens: "marisco") } ])
      expect(Meal.count).to eq(0)

      apply(meal_block, dry_run: true)
      expect(response).to have_http_status(:ok)
      expect(body["report"]["blocked"].first["recipe_id"]).to eq(recipe.id)
    end

    it "answers 422 for bad options, a missing block, and 404 for another organization's block" do
      apply(block, starts_on: "2027-13-01")
      expect_calendar_error("invalid_dates")

      apply(block, until: (monday + 400).to_s)
      expect_calendar_error("span_too_long")

      apply(block, weekdays: [ 8 ])
      expect_calendar_error("invalid_weekdays")

      apply(block, mode: "merge")
      expect_calendar_error("invalid_mode")

      post "#{base}/apply", params: { starts_on: monday.to_s }, headers: headers, as: :json
      expect_calendar_error("block_required")

      apply(session_block(create(:organization)))
      expect(response).to have_http_status(:not_found)
      expect(body["error"]).to eq(I18n.t("errors.not_found"))
    end
  end

  describe "POST copy / move / engine-draft / undo" do
    let!(:plan) { create(:training_plan, user: client, starts_on: monday) }
    let!(:session) { create(:session, training_plan: plan, day: 2, name: "Martes") }

    it "duplicates a week" do
      post "#{base}/copy", params: { from: monday.to_s, to: (monday + 6).to_s, targets: [ (monday + 7).to_s ] },
                           headers: headers, as: :json

      expect(response).to have_http_status(:created)
      expect(body["operation"]).to include("kind" => "copy", "options" => include("scope" => "all"))
      expect(dated_sessions(client)).to eq([ [ monday + 1, "Martes" ], [ monday + 8, "Martes" ] ])
    end

    it "previews a copy and validates it" do
      post "#{base}/copy", params: { from: monday.to_s, to: monday.to_s, targets: [ (monday + 7).to_s ], dry_run: true },
                           headers: headers, as: :json
      expect_calendar_error("nothing_to_copy")

      post "#{base}/copy", params: { from: monday.to_s, to: (monday + 6).to_s, targets: [] }, headers: headers, as: :json
      expect_calendar_error("invalid_targets")

      post "#{base}/copy", params: { from: monday.to_s, to: (monday + 6).to_s, targets: [ (monday + 7).to_s ],
                                     dry_run: true }, headers: headers, as: :json
      expect(response).to have_http_status(:ok)
      expect(body["report"]["counts"]).to include("sessions" => 1)
    end

    it "moves a session and undo puts it back" do
      post "#{base}/move", params: { type: "session", id: session.id, to_date: (monday + 4).to_s }, headers: headers,
                           as: :json

      expect(response).to have_http_status(:created)
      expect(body["report"]["moved"]).to include("from_date" => "2027-01-05", "to_date" => "2027-01-08")
      expect(session.reload.day).to eq(5)

      post "#{base}/undo", headers: headers
      expect(session.reload.day).to eq(2)
    end

    it "refuses to move a completed session, and 404s another user's" do
      create(:completion, user: client, kind: "session", entity_id: session.id, plan_id: plan.id)
      post "#{base}/move", params: { type: "session", id: session.id, to_date: (monday + 4).to_s }, headers: headers,
                           as: :json
      expect_calendar_error("completed_item")

      post "#{base}/move", params: { type: "session", id: create(:session).id, to_date: (monday + 4).to_s },
                           headers: headers, as: :json
      expect(response).to have_http_status(:not_found)
    end

    it "writes an engine draft" do
      seed_catalog!
      create(:profile, user: client, sport: "trail", days_per_week: 3)

      post "#{base}/engine-draft", params: { starts_on: (monday + 7).to_s, scope: "training" }, headers: headers,
                                   as: :json

      expect(response).to have_http_status(:created)
      expect(body["operation"]).to include("kind" => "engine_draft")
      expect(body["report"]["counts"]).to include("sessions" => 3)
    end

    it "answers 422 for an engine draft without profile or with an unsupported sport" do
      post "#{base}/engine-draft", params: { starts_on: monday.to_s }, headers: headers, as: :json
      expect_calendar_error("profile_required")

      create(:profile, user: client, sport: "boxing")
      post "#{base}/engine-draft", params: { starts_on: monday.to_s, scope: "training" }, headers: headers, as: :json
      expect(response).to have_http_status(:unprocessable_content)
      expect(body["code"]).to eq("unsupported_sport")
    end

    it "answers 422 when there is nothing to undo" do
      post "#{base}/undo", headers: headers

      expect_calendar_error("nothing_to_undo")
    end
  end

  describe "operations" do
    it "lists latest first with a limit and reapplies an apply" do
      block = session_block(organization, name: "V1")
      apply(block)
      first_id = body["operation"]["id"]
      apply(session_block(organization), mode: "append")

      get "#{base}/operations", params: { limit: 1 }, headers: headers
      expect(response).to have_http_status(:ok)
      expect(body.size).to eq(1)
      expect(body.first).to include("kind" => "apply", "counts" => include("sessions" => 1))

      get "#{base}/operations", headers: headers
      expect(body.map { |operation| operation["id"] }.last).to eq(first_id)

      block.update!(name: "V2")
      post "#{base}/operations/#{first_id}/reapply", headers: headers
      expect(response).to have_http_status(:created)
      expect(body["operation"]).to include("kind" => "reapply", "reapplied_from_id" => first_id)
      expect(dated_sessions(client).map(&:last)).to include("V2")
    end

    it "ignores the operations another organization ran on the same client (list, undo flag, reapply, undo)" do
      foreign = CalendarOperation.create!(organization: create(:organization), client: client, kind: "apply",
                                          payload: { "options" => { "starts_on" => "2027-01-04" } })

      get "#{base}/operations", headers: headers
      expect(body).to eq([])

      get_calendar
      expect(body["undo_available"]).to be(false)

      post "#{base}/operations/#{foreign.id}/reapply", headers: headers
      expect(response).to have_http_status(:not_found)

      post "#{base}/undo", headers: headers
      expect_calendar_error("nothing_to_undo")
      expect(foreign.reload.undone_at).to be_nil
    end

    it "404s an operation of another client and 422s one that can't be reapplied" do
      other = CalendarOperation.create!(organization: organization, client: create(:user), kind: "apply")
      post "#{base}/operations/#{other.id}/reapply", headers: headers
      expect(response).to have_http_status(:not_found)

      copy = CalendarOperation.create!(organization: organization, client: client, kind: "copy")
      post "#{base}/operations/#{copy.id}/reapply", headers: headers
      expect_calendar_error("not_reapplicable")
    end
  end

  describe "point edits" do
    let(:plan) { create(:training_plan, user: client, starts_on: monday) }
    let(:session) { create(:session, training_plan: plan, day: 3).tap { |row| create(:session_exercise, session: row) } }
    let(:meal_plan) { create(:nutrition_plan, user: client, starts_on: monday) }
    let(:meal) { create(:meal, nutrition_plan: meal_plan, day: 1, type: "lunch") }

    it "PATCHes a session and replaces its exercises" do
      exercise = create(:exercise, :private_item, organization: organization)

      patch "#{base}/sessions/#{session.id}", params: { name: "Series", type: "run_quality", notes: "8x400" },
                                              headers: headers, as: :json
      expect(response).to have_http_status(:ok)
      expect(body).to include("name" => "Series", "type" => "run_quality", "notes" => "8x400", "date" => "2027-01-06")

      put "#{base}/sessions/#{session.id}/exercises",
          params: { exercises: [ { exercise_id: exercise.id, sets: 8, distance_m: 400, metrics: { pace: "4:00" } } ] },
          headers: headers, as: :json
      expect(response).to have_http_status(:ok)
      expect(body["exercises"].map { |row| row.slice("sets", "distance_m", "metrics", "position") })
        .to eq([ { "sets" => 8, "distance_m" => 400, "metrics" => { "pace" => "4:00" }, "position" => 0 } ])
      expect(body["exercises"].first["exercise"]["id"]).to eq(exercise.id)
    end

    it "answers 422 for an invalid session edit" do
      patch "#{base}/sessions/#{session.id}", params: { type: "yoga" }, headers: headers, as: :json
      expect(response).to have_http_status(:unprocessable_content)
      expect(body["error"]).to be_present

      put "#{base}/sessions/#{session.id}/exercises", params: { exercises: [ { exercise_id: create(:exercise, :private_item).id } ] },
                                                      headers: headers, as: :json
      expect_calendar_error("exercise_not_available")

      put "#{base}/sessions/#{session.id}/exercises", params: { exercises: [ 1 ] }, headers: headers, as: :json
      expect_calendar_error("invalid_exercises")
    end

    it "PATCHes a meal, warning on a diet mismatch and refusing an allergen" do
      create(:profile, user: client, diet_prefs: %w[vegetarian], allergies: %w[marisco])
      steak = create(:recipe, tags: %w[high_protein])
      shellfish = create(:recipe).tap { |r| create(:recipe_food, recipe: r, food: create(:food, allergens: %w[marisco])) }

      patch "#{base}/meals/#{meal.id}", params: { recipe_id: steak.id, servings: 2, time: "13:30" }, headers: headers,
                                        as: :json
      expect(response).to have_http_status(:ok)
      expect(body).to include("servings" => 2.0, "time" => "13:30", "recipe" => include("id" => steak.id))
      expect(body["warnings"].map { |warning| warning["code"] }).to eq(%w[diet_mismatch])

      patch "#{base}/meals/#{meal.id}", params: { recipe_id: shellfish.id }, headers: headers, as: :json
      expect(response).to have_http_status(:unprocessable_content)
      expect(body).to include("code" => "allergen_conflict",
                              "error" => I18n.t("errors.calendar.allergen_conflict", recipes: shellfish.name))
      expect(body["details"]["blocked"].first["recipe_id"]).to eq(shellfish.id)
    end

    it "DELETEs a session and a meal, but not a completed one" do
      delete "#{base}/sessions/#{session.id}", headers: headers
      expect(response).to have_http_status(:no_content)
      expect(Session.exists?(session.id)).to be(false)

      create(:completion, user: client, kind: "meal", entity_id: meal.id, plan_id: meal_plan.id)
      delete "#{base}/meals/#{meal.id}", headers: headers
      expect_calendar_error("completed_item")
    end

    it "404s another user's items" do
      patch "#{base}/sessions/#{create(:session).id}", params: { name: "x" }, headers: headers, as: :json
      expect(response).to have_http_status(:not_found)

      delete "#{base}/meals/#{create(:meal).id}", headers: headers
      expect(response).to have_http_status(:not_found)
    end
  end
end
