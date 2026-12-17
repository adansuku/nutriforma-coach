# frozen_string_literal: true

require "rails_helper"

# NUTRI-048: what the athlete sees of the plans a coach lays on their
# calendar — the current plan first, the new fields, and private library
# items that are in their own plan.
RSpec.describe "V1 athlete plans written by a coach", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }
  let(:headers) { auth_header_for(user).merge("X-Time-Zone" => "Europe/Madrid") }
  let(:monday) { Date.new(2027, 1, 11) }
  let(:organization) { create(:organization) }
  let(:block) { create(:block, organization: organization) }

  def on_wednesday(&)
    travel_to(Time.utc(2027, 1, 13, 10), &)
  end

  describe "plan list order" do
    it "puts the started plans first (latest start, then week) and the upcoming ones after, nearest first" do
      past = create(:training_plan, user: user, starts_on: monday - 7, week: 1)
      current = create(:training_plan, user: user, starts_on: monday, week: 2)
      far = create(:training_plan, user: user, starts_on: monday + 14, week: 3)
      near = create(:training_plan, user: user, starts_on: monday + 7, week: 4)
      legacy = create(:training_plan, user: user, starts_on: nil, week: 5)

      on_wednesday { get "/v1/training-plans", headers: headers }

      expect(response.parsed_body.map { |plan| plan["id"] }).to eq([ current, past, legacy, near, far ].map(&:id))
    end

    it "breaks a tie on the same start by the highest week, for nutrition too" do
      older = create(:nutrition_plan, user: user, starts_on: monday, week: 1)
      newer = create(:nutrition_plan, user: user, starts_on: monday, week: 2)
      upcoming = create(:nutrition_plan, user: user, starts_on: monday + 7, week: 3, origin: "coach")

      on_wednesday { get "/v1/nutrition-plans", headers: headers }

      expect(response.parsed_body.map { |plan| plan["id"] }).to eq([ newer, older, upcoming ].map(&:id))
      expect(response.parsed_body.last).to include("origin" => "coach", "source_block_id" => nil)
    end

    it "keeps the old order (week desc) for engine-only users" do
      plans = Array.new(3) { |i| create(:training_plan, user: user, starts_on: monday - (7 * (2 - i)), week: i + 1) }

      on_wednesday { get "/v1/training-plans", headers: headers }

      expect(response.parsed_body.map { |plan| plan["week"] }).to eq([ 3, 2, 1 ])
      expect(response.parsed_body.first["id"]).to eq(plans.last.id)
    end
  end

  # A coach lays weeks ahead (week = creation ordinal), so the highest week
  # is no longer the current one: the check-in must count the plan the
  # athlete is living, like the plan list does.
  describe "weekly check-in with weeks laid ahead" do
    let!(:current) do
      create(:training_plan, user: user, starts_on: monday, week: 1).tap do |plan|
        3.times { |i| create(:session, training_plan: plan, day: i + 1) }
        create(:completion, user: user, kind: "session", plan_id: plan.id, day: 1)
        create(:completion, user: user, kind: "session", plan_id: plan.id, day: 2)
      end
    end

    before do
      ahead = create(:training_plan, user: user, starts_on: monday + 7, week: 2, origin: "coach")
      create(:session, training_plan: ahead, day: 1, origin: "coach")
    end

    it "prepares it from the current plan, not the furthest one" do
      on_wednesday { get "/v1/checkins/prepare", headers: headers }

      expect(response.parsed_body).to include("workouts_done" => 2, "workouts_planned" => 3)
    end

    it "gives the adjustment engine the sessions planned in the current plan" do
      create(:profile, user: user)
      allow(Rules::CheckinContext).to receive(:new).and_call_original

      on_wednesday { ProcessCheckin.new(user, attributes_for(:checkin, workouts_done: 2)).call }

      expect(Rules::CheckinContext).to have_received(:new).with(hash_including(workouts_planned: 3))
    end
  end

  describe "training plan detail" do
    it "exposes the coach fields, every prescription column and all the sessions of a day" do
      plan = create(:training_plan, user: user, starts_on: monday, origin: "coach", source_block_id: block.id)
      second = create(:session, training_plan: plan, day: 2, position: 1, name: "Técnica", origin: "coach")
      first = create(:session, training_plan: plan, day: 2, position: 0, name: "Fuerza", sport: "strength",
                               notes: "Calentar", origin: "coach", source_block_id: block.id, type: "strength")
      create(:session_exercise, session: first, sets: 3, duration_seconds: 30, distance_m: 200, intensity: "RPE 7",
                                rounds: 2, notes: "lento", metrics: { "rpe" => 7 })

      on_wednesday { get "/v1/training-plans/#{plan.id}", headers: headers }

      body = response.parsed_body
      expect(body).to include("origin" => "coach", "source_block_id" => block.id)
      expect(body["days"][1]).to include("rest" => false, "session_id" => first.id, "session_ids" => [ first.id, second.id ])
      expect(body["days"][0]).to include("rest" => true, "session_id" => nil, "session_ids" => [])
      expect(body["sessions"].map { |session| session["id"] }).to eq([ first.id, second.id ])
      expect(body["sessions"].first).to include("name" => "Fuerza", "sport" => "strength", "notes" => "Calentar",
                                                "position" => 0, "origin" => "coach")
      expect(body["sessions"].first["exercises"].first)
        .to include("duration_seconds" => 30, "distance_m" => 200, "intensity" => "RPE 7", "rounds" => 2,
                    "notes" => "lento", "metrics" => { "rpe" => 7 }, "sets" => 3)
    end
  end

  describe "nutrition plan detail" do
    it "exposes origin, notes, servings and the meal's own time (else the profile's)" do
      create(:profile, user: user)
      plan = create(:nutrition_plan, user: user, starts_on: monday, origin: "coach")
      own = create(:meal, nutrition_plan: plan, day: 1, type: "dinner", time: "19:45", notes: "Sin sal", servings: 1.5,
                          origin: "coach")
      default = create(:meal, nutrition_plan: plan, day: 1, type: "lunch")

      on_wednesday { get "/v1/nutrition-plans/#{plan.id}", headers: headers }

      meals = response.parsed_body["meals"]
      expect(response.parsed_body["origin"]).to eq("coach")
      expect(meals.map { |meal| meal["id"] }).to eq([ default.id, own.id ])
      expect(meals.last).to include("time" => "19:45", "notes" => "Sin sal", "servings" => 1.5, "origin" => "coach")
      expect(meals.first).to include("time" => "14:00", "origin" => "engine")
    end
  end

  describe "private library items in the athlete's own plan" do
    let(:private_exercise) { create(:exercise, :private_item, organization: organization) }
    let(:private_recipe) { create(:recipe, :private_item, organization: organization) }

    it "opens a private exercise or recipe that is in one of their sessions or meals" do
      plan = create(:training_plan, user: user)
      create(:session_exercise, session: create(:session, training_plan: plan), exercise: private_exercise)
      create(:meal, nutrition_plan: create(:nutrition_plan, user: user), recipe: private_recipe)

      get "/v1/exercises/#{private_exercise.id}", headers: headers
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["id"]).to eq(private_exercise.id)

      get "/v1/recipes/#{private_recipe.id}", headers: headers
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["id"]).to eq(private_recipe.id)
    end

    it "still 404s a private item that is only in someone else's plan" do
      other_plan = create(:training_plan)
      create(:session_exercise, session: create(:session, training_plan: other_plan), exercise: private_exercise)
      create(:meal, recipe: private_recipe)

      get "/v1/exercises/#{private_exercise.id}", headers: headers
      expect(response).to have_http_status(:not_found)

      get "/v1/recipes/#{private_recipe.id}", headers: headers
      expect(response).to have_http_status(:not_found)
    end
  end
end
