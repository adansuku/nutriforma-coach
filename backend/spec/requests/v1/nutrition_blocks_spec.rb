# frozen_string_literal: true

require "rails_helper"

# NUTRI-047: nutrition blocks (meal, nutrition day, nutrition week) on the
# organization's blocks API: totals, scaling and saving a plan day.
RSpec.describe "V1::Blocks nutrition", type: :request do
  let(:organization) { create(:organization) }
  let(:owner) { member("owner") }
  let(:coach) { member("coach") }
  let(:other_coach) { member("coach") }
  let(:assistant) { member("assistant") }
  let(:outsider) { create(:user, :coach) }
  let(:path) { "/v1/organizations/#{organization.id}/blocks" }
  let(:nuts) { create(:food, allergens: %w[frutos_secos]) }
  let(:oats) { create(:recipe, name: "Avena", kcal: 450, protein: 18, carbs: 70, fat: 10, fiber_g: 9, tags: %w[vegan]) }
  let(:rice) { create(:recipe, name: "Arroz", kcal: 480, protein: 30, carbs: 60, fat: 12, fiber_g: 4, tags: %w[vegetarian]) }
  let(:yogurt) { create(:recipe, name: "Yogur", kcal: 230, protein: 15, carbs: 20, fat: 8, fiber_g: 2, tags: %w[vegetarian]) }
  let(:salmon) { create(:recipe, name: "Salmón", kcal: 512, protein: 40, carbs: 20, fat: 28, fiber_g: 3, tags: []) }

  def member(role)
    create(:membership, organization: organization, role: role).user
  end

  def json
    response.parsed_body
  end

  def create_via_api(user, body)
    post path, params: body, headers: auth_header_for(user), as: :json
    expect(response).to have_http_status(:created), response.body
    json
  end

  # 4 meals, 2 400 kcal: 450 + 480 × 2.25 + 230 + 512 × 1.25.
  def day_rows
    [ { recipe_id: oats.id, meal_type: "breakfast", time: "08:00" },
      { recipe_id: rice.id, servings: 2.25, meal_type: "lunch", time: "14:00" },
      { recipe_id: yogurt.id, meal_type: "snack" },
      { recipe_id: salmon.id, servings: 1.25, meal_type: "dinner", time: "21:00" } ]
  end

  def scale(user, block, body)
    post "#{path}/#{block.is_a?(Hash) ? block['id'] : block.id}/scale", params: body, headers: auth_header_for(user), as: :json
  end

  describe "acceptance criterion" do
    it "scales a 2 400 kcal nutrition day to 2 000 kcal (±2 %) as a copy, leaving the original untouched" do
      day = create_via_api(coach, kind: "nutrition_day", name: "Día tipo", recipes: day_rows)
      expect(day["nutrition"]["totals"]["kcal"]).to eq(2400)

      scale(coach, day, target_kcal: 2000)

      expect(response).to have_http_status(:created)
      copy = json
      expect(copy).to include("kind" => "nutrition_day", "status" => "draft", "copied_from_id" => day["id"],
                              "name" => "Día tipo · 2000 kcal", "version" => 1)
      expect(copy["nutrition"]["totals"]["kcal"]).to be_within(40).of(2000)
      %w[protein carbs fat].each do |macro|
        expected = day["nutrition"]["totals"][macro] * 2000 / 2400
        expect(copy["nutrition"]["totals"][macro]).to be_within(expected * 0.02).of(expected)
      end
      expect(copy["meals"].pluck("meal_type")).to eq(%w[breakfast lunch snack dinner])

      get "#{path}/#{day['id']}", headers: auth_header_for(coach)
      expect(json["nutrition"]).to eq(day["nutrition"])
      expect(json["recipes"].pluck("servings")).to eq([ 1.0, 2.25, 1.0, 1.25 ])
      expect(json["version"]).to eq(1)
    end
  end

  describe "POST / GET show" do
    it "creates a nutrition day with recipes, meals and totals computed by the backend" do
      create(:recipe_food, recipe: rice, food: nuts)
      body = create_via_api(coach, kind: "nutrition_day", name: "Día", sport: "trail",
                                   recipes: [ { recipe_id: oats.id, meal_type: "breakfast", time: "08:00" },
                                              { recipe_id: rice.id, servings: 1.5, meal_type: "lunch", time: "14:00" },
                                              { recipe_id: yogurt.id, meal_type: "breakfast", notes: "Con fruta" } ])

      expect(body).to include("kind" => "nutrition_day", "length_days" => 1, "items_count" => 3, "session_type" => nil)
      expect(body.keys).to include("recipes", "meals", "nutrition")
      expect(body).not_to include("exercises", "slots")
      expect(body["nutrition"]).to eq(
        "totals" => { "kcal" => 1400, "protein" => 78.0, "carbs" => 180.0, "fat" => 36.0, "fiber_g" => 17.0 },
        "daily_average" => nil, "days_count" => nil, "complete" => true,
        "diet_tags" => %w[vegetarian], "allergens" => %w[frutos_secos]
      )
      first = body["recipes"].first
      expect(first.keys).to match_array(%w[id position servings meal_type time notes recipe totals])
      expect(first["recipe"].keys).to match_array(%w[id name kcal protein carbs fat fiber_g tags image_url status
                                                     organization_id allergens])
      expect(body["recipes"].map { |row| [ row["position"], row.dig("recipe", "name"), row["servings"] ] })
        .to eq([ [ 0, "Avena", 1.0 ], [ 1, "Arroz", 1.5 ], [ 2, "Yogur", 1.0 ] ])
      expect(body["recipes"][1]["totals"]).to eq("kcal" => 720, "protein" => 45.0, "carbs" => 90.0, "fat" => 18.0,
                                                 "fiber_g" => 6.0)
      expect(body["recipes"][1]["recipe"]["allergens"]).to eq(%w[frutos_secos])
      expect(body["meals"]).to eq([
        { "meal_type" => "breakfast", "time" => "08:00", "recipe_row_ids" => [ body["recipes"][0]["id"], body["recipes"][2]["id"] ],
          "totals" => { "kcal" => 680, "protein" => 33.0, "carbs" => 90.0, "fat" => 18.0, "fiber_g" => 11.0 } },
        { "meal_type" => "lunch", "time" => "14:00", "recipe_row_ids" => [ body["recipes"][1]["id"] ],
          "totals" => { "kcal" => 720, "protein" => 45.0, "carbs" => 90.0, "fat" => 18.0, "fiber_g" => 6.0 } }
      ])
    end

    it "creates a meal block whose rows don't need a meal type" do
      body = create_via_api(coach, kind: "meal", name: "Desayuno", recipes: [ { recipe_id: oats.id }, { recipe_id: oats.id, servings: 0.5 } ])

      expect(body["nutrition"]["totals"]["kcal"]).to eq(675)
      expect(body["meals"]).to match([ a_hash_including("meal_type" => nil, "time" => nil) ])
    end

    it "creates a nutrition week whose children carry their nutrition summary" do
      light = create_via_api(coach, kind: "nutrition_day", name: "Ligero", recipes: [ { recipe_id: oats.id, meal_type: "lunch" } ])
      heavy = create_via_api(coach, kind: "nutrition_day", name: "Fuerte", recipes: day_rows)

      week = create_via_api(coach, kind: "nutrition_week", name: "Semana tipo",
                                   slots: [ { child_block_id: light["id"], day_offset: 0 },
                                            { child_block_id: heavy["id"], day_offset: 3 } ])

      expect(week).to include("length_days" => 7, "items_count" => 2)
      expect(week["nutrition"]).to include("days_count" => 2, "complete" => true, "diet_tags" => [])
      expect(week["nutrition"]["totals"]["kcal"]).to eq(2850)
      expect(week["nutrition"]["daily_average"]["kcal"]).to eq(1425)
      expect(week["slots"].map { |slot| [ slot["day_offset"], slot.dig("child", "nutrition", "totals", "kcal") ] })
        .to eq([ [ 0, 450 ], [ 3, 2400 ] ])
    end

    it "derives vegetarian from vegan + vegetarian recipes" do
      body = create_via_api(coach, kind: "meal", name: "Veg", recipes: [ { recipe_id: oats.id }, { recipe_id: yogurt.id } ])

      expect(body["nutrition"]["diet_tags"]).to eq(%w[vegetarian])
    end

    it "returns 422 for invalid nutrition blocks and saves nothing" do
      monday = create(:block, :nutrition_day, organization: organization)
      tuesday = create(:block, :nutrition_day, organization: organization)
      meal = create(:block, :meal, organization: organization)
      [
        { kind: "nutrition_day", name: "D", recipes: [ { recipe_id: oats.id } ] },
        { kind: "nutrition_week", name: "W", slots: [ { child_block_id: monday.id, day_offset: 3 },
                                                      { child_block_id: tuesday.id, day_offset: 3 } ] },
        { kind: "nutrition_week", name: "W", slots: [ { child_block_id: meal.id, day_offset: 0 } ] },
        { kind: "nutrition_day", name: "D", recipes: [ { recipe_id: create(:recipe, :draft).id, meal_type: "lunch" } ] },
        { kind: "nutrition_day", name: "D", recipes: [ { recipe_id: oats.id, meal_type: "lunch", servings: 0 } ] },
        { kind: "nutrition_day", name: "D", recipes: [ { recipe_id: oats.id, meal_type: "lunch", time: "9h" } ] },
        { kind: "nutrition_day", name: "D", recipes: "x" },
        { kind: "nutrition_day", name: "D", exercises: [] },
        { kind: "training_session", name: "S", recipes: [] },
        { kind: "meal", name: "M", sport: "trail", session_type: "long_run" }
      ].each do |body|
        post path, params: body, headers: auth_header_for(coach), as: :json

        expect(response).to have_http_status(:unprocessable_content), body.inspect
        expect(json["error"]).to be_present
        expect(json["error"]).not_to match(/translation missing/i)
      end
      expect(Block.count).to eq(3)
    end

    it "explains the localized errors of a day row and a taken day" do
      post path, params: { kind: "nutrition_day", name: "D", recipes: [ { recipe_id: oats.id } ] },
                 headers: auth_header_for(coach), as: :json
      expect(json["error"]).to include(I18n.t("activerecord.errors.models.block_recipe.attributes.meal_type.required_in_day"))

      day = create(:block, :nutrition_day, organization: organization)
      post path, params: { kind: "nutrition_week", name: "W", slots: [ { child_block_id: day.id, day_offset: 3 },
                                                                       { child_block_id: day.id, day_offset: 3 } ] },
                 headers: auth_header_for(coach), as: :json
      expect(json["error"]).to include(I18n.t("activerecord.errors.models.block_slot.attributes.day_offset.day_taken"))
    end
  end

  describe "PATCH, duplicate, DELETE" do
    it "replaces the recipes when sent and increments the version" do
      day = create_via_api(coach, kind: "nutrition_day", name: "D", recipes: day_rows)

      patch "#{path}/#{day['id']}", params: { version: 1, recipes: [ { recipe_id: rice.id, meal_type: "lunch" } ] },
                                    headers: auth_header_for(coach), as: :json

      expect(response).to have_http_status(:ok)
      expect(json).to include("version" => 2, "items_count" => 1)
      expect(json["nutrition"]["totals"]["kcal"]).to eq(480)
    end

    it "duplicates a nutrition day with its recipes" do
      day = create_via_api(coach, kind: "nutrition_day", name: "D", recipes: day_rows)

      post "#{path}/#{day['id']}/duplicate", headers: auth_header_for(coach)

      expect(response).to have_http_status(:created)
      expect(json["recipes"].map { |row| row.dig("recipe", "id") }).to eq(day["recipes"].map { |row| row.dig("recipe", "id") })
      expect(json["nutrition"]).to eq(day["nutrition"])
    end

    it "refuses to delete a day used in a week (422 in_use)" do
      day = create(:block, :nutrition_day, organization: organization, created_by: coach)
      create(:block_slot, parent_block: create(:block, :nutrition_week, organization: organization), child_block: day)

      delete "#{path}/#{day.id}", headers: auth_header_for(coach)

      expect(response).to have_http_status(:unprocessable_content)
      expect(json["error"]).to eq(I18n.t("errors.blocks.in_use"))
    end
  end

  describe "GET index" do
    it "adds nutrition to every summary (null for training) and filters by recipe_id" do
      day = create(:block, :nutrition_day, organization: organization, name: "B día")
      create(:block_recipe, block: day, recipe: oats, servings: 2)
      meal = create(:block, :meal, organization: organization, name: "A comida")
      create(:block_recipe, block: meal, recipe: rice, meal_type: nil)
      training = create(:block, organization: organization, name: "C sesión")

      get path, headers: auth_header_for(assistant)

      expect(json.map { |item| [ item["name"], item["items_count"], item.dig("nutrition", "totals", "kcal") ] })
        .to eq([ [ "A comida", 1, 480 ], [ "B día", 1, 900 ], [ "C sesión", 0, nil ] ])
      expect(json.last["nutrition"]).to be_nil

      get path, params: { recipe_id: oats.id }, headers: auth_header_for(assistant)
      expect(json.pluck("id")).to eq([ day.id ])
      get path, params: { recipe_id: "not-a-uuid" }, headers: auth_header_for(assistant)
      expect(json).to eq([])
      expect(training).to be_persisted
    end

    it "doesn't grow with the number of nutrition blocks (no N+1)" do
      owner
      add = lambda do
        day = create(:block, :nutrition_day, organization: organization)
        create(:block_recipe, block: day, recipe: create(:recipe))
        meal = create(:block, :meal, organization: organization)
        create(:block_recipe, block: meal, recipe: create(:recipe), meal_type: nil)
        week = create(:block, :nutrition_week, organization: organization)
        create(:block_slot, parent_block: week, child_block: day)
      end
      queries = lambda do
        count = 0
        callback = ->(*, payload) { count += 1 unless payload[:name].in?(%w[SCHEMA TRANSACTION]) || payload[:cached] }
        ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { get path, headers: auth_header_for(owner) }
        expect(response).to have_http_status(:ok)
        count
      end
      add.call
      baseline = queries.call
      3.times { add.call }

      expect(queries.call).to eq(baseline)
      expect(json.size).to eq(12)
    end
  end

  describe "GET schedule" do
    it "is 422 for a nutrition block" do
      day = create(:block, :nutrition_day, organization: organization)

      get "#{path}/#{day.id}/schedule", headers: auth_header_for(owner)

      expect(response).to have_http_status(:unprocessable_content)
      expect(json["error"]).to eq(I18n.t("errors.blocks.not_supported"))
    end
  end

  describe "POST scale" do
    let(:day) { create(:block, :nutrition_day, :published, organization: organization, created_by: coach, version: 2) }

    before do
      day_rows.each_with_index do |row, index|
        create(:block_recipe, block: day, recipe_id: row[:recipe_id], servings: row[:servings] || 1.0,
                              meal_type: row[:meal_type], position: index)
      end
    end

    it "scales in place (200), keeping the rows and incrementing the version" do
      row_ids = day.block_recipes.map(&:id)

      scale(coach, day, target_kcal: 2000, in_place: true, version: 2)

      expect(response).to have_http_status(:ok)
      expect(json).to include("id" => day.id, "version" => 3, "name" => day.name)
      expect(json["recipes"].pluck("id")).to eq(row_ids)
      expect(json["nutrition"]["totals"]["kcal"]).to be_within(40).of(2000)
    end

    it "is 409 with the current version when scaling in place a stale version" do
      scale(coach, day, target_kcal: 2000, in_place: true, version: 1)

      expect(response).to have_http_status(:conflict)
      expect(json).to include("current_version" => 2)
    end

    it "is 422 for a week, an empty day and a target out of range" do
      empty = create(:block, :nutrition_day, organization: organization)
      week = create(:block, :nutrition_week, organization: organization)
      [ [ week, { target_kcal: 2000 } ], [ empty, { target_kcal: 2000 } ], [ day, { target_kcal: 50 } ],
        [ day, { target_kcal: 20_000 } ], [ day, { target_kcal: "dos mil" } ], [ day, {} ],
        [ create(:block, organization: organization), { target_kcal: 2000 } ] ].each do |block, body|
        scale(coach, block, body)

        expect(response).to have_http_status(:unprocessable_content), [ block.kind, body ].inspect
        expect(json["error"]).to be_present
      end
      expect(json["error"]).to include(I18n.t("activerecord.errors.models.block.attributes.kind.not_supported"))
      expect(Block.where.not(copied_from_id: nil)).to be_empty
    end

    it "is 404 for another organization's block and for a non-member" do
      scale(owner, create(:block, :nutrition_day), target_kcal: 2000)
      expect(response).to have_http_status(:not_found)

      scale(outsider, day, target_kcal: 2000)
      expect(response).to have_http_status(:not_found)
    end

    # copy = create (edit_library); in place = update (assistant :draft only).
    {
      owner: { copy: 201, in_place_published: 200, in_place_draft: 200 },
      coach: { copy: 201, in_place_published: 200, in_place_draft: 200 },
      other_coach: { copy: 201, in_place_published: 200, in_place_draft: 200 },
      assistant: { copy: 201, in_place_published: 403, in_place_draft: 200 },
      outsider: { copy: 404, in_place_published: 404, in_place_draft: 404 }
    }.each do |role, expected|
      expected.each do |action, code|
        it "#{role} #{action} → #{code}" do
          day.update!(status: "draft") if action == :in_place_draft
          scale(public_send(role), day, target_kcal: 2000, in_place: action != :copy)

          expect(response.status).to eq(code)
        end
      end
    end
  end

  describe "POST from_plan_day" do
    let(:client) { create(:profile, sport: "road", meal_times: { "dinner" => "20:30" }).user }
    let(:plan) { create(:nutrition_plan, user: client) }

    before do
      create(:meal, nutrition_plan: plan, day: 3, type: "dinner", recipe: salmon, servings: nil)
      create(:meal, nutrition_plan: plan, day: 3, type: "breakfast", recipe: oats, servings: 2)
    end

    def save_day(user, extra = {})
      post "#{path}/from_plan_day", params: { nutrition_plan_id: plan.id, day: 3, name: "Día de Ana" }.merge(extra),
                                    headers: auth_header_for(user), as: :json
    end

    it "saves a client's plan day as a plan-sourced nutrition day" do
      create(:coach_client, :archived, organization: organization, coach: coach, client: client)

      save_day(coach, tags: %w[carrera])

      expect(response).to have_http_status(:created)
      expect(json).to include("kind" => "nutrition_day", "source" => "plan", "sport" => "road", "status" => "draft",
                              "name" => "Día de Ana", "tags" => %w[carrera], "items_count" => 2)
      expect(json["recipes"].map { |row| [ row.dig("recipe", "id"), row["servings"], row["meal_type"], row["time"] ] })
        .to eq([ [ oats.id, 2.0, "breakfast", "08:00" ], [ salmon.id, 1.0, "dinner", "20:30" ] ])
      expect(json["nutrition"]["totals"]["kcal"]).to eq(900 + 512)
    end

    it "is 404 for a plan out of the user's reach, of an invited link or unknown" do
      link = create(:coach_client, :active, organization: organization, coach: other_coach, client: client)

      save_day(coach)
      expect(response).to have_http_status(:not_found)

      link.update!(status: "invited")
      save_day(owner)
      expect(response).to have_http_status(:not_found)

      save_day(owner, nutrition_plan_id: SecureRandom.uuid)
      expect(response).to have_http_status(:not_found)
      save_day(outsider)
      expect(response).to have_http_status(:not_found)
      expect(Block.count).to eq(0)
    end

    it "is 422 for a day without meals or outside 1..7" do
      create(:coach_client, :active, organization: organization, coach: coach, client: client)

      save_day(coach, day: 5)
      expect(response).to have_http_status(:unprocessable_content)
      expect(json["error"]).to include(I18n.t("activerecord.errors.models.block.attributes.recipes.empty_plan_day"))

      save_day(coach, day: 9)
      expect(response).to have_http_status(:unprocessable_content)
      expect(json["error"]).to eq(I18n.t("activerecord.errors.models.block.attributes.base.plan_day_outside_week"))
      expect(Block.count).to eq(0)
    end

    it "lets an assigned assistant save drafts only (403 for published)" do
      link = create(:coach_client, :active, organization: organization, coach: coach, client: client)

      save_day(assistant)
      expect(response).to have_http_status(:not_found)

      create(:coach_client_assistant, coach_client: link, assistant: assistant)
      save_day(assistant, status: "published")
      expect(response).to have_http_status(:forbidden)

      save_day(assistant)
      expect(response).to have_http_status(:created)
    end

    {
      owner: 201, coach: 201, other_coach: 404, outsider: 404
    }.each do |role, code|
      it "#{role} → #{code} for a client of the coach" do
        create(:coach_client, :active, organization: organization, coach: coach, client: client)

        save_day(public_send(role))

        expect(response.status).to eq(code)
      end
    end
  end
end
