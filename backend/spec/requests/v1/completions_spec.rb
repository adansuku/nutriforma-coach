# frozen_string_literal: true

require "rails_helper"

RSpec.describe "V1 completions", type: :request do
  let(:user) { create(:user) }
  let(:headers) { auth_header_for(user) }

  # Not memoized: several examples issue more than one request.
  def body
    response.parsed_body
  end

  let(:training_plan) { create(:training_plan, user: user) }
  let(:session) { create(:session, training_plan: training_plan, day: 2) }
  let!(:first) { create(:session_exercise, session: session, position: 1) }
  let!(:second) { create(:session_exercise, session: session, position: 2) }

  let(:nutrition_plan) do
    create(:nutrition_plan, user: user, target_kcal: 2350, protein: 160.0, carbs: 260.0, fat: 70.0)
  end
  let(:breakfast) do
    create(:meal, nutrition_plan: nutrition_plan, day: 1, type: "breakfast",
                  recipe: create(:recipe, kcal: 450, protein: 25.0, carbs: 55.0, fat: 12.0))
  end
  let(:lunch) do
    create(:meal, nutrition_plan: nutrition_plan, day: 1, type: "lunch",
                  recipe: create(:recipe, kcal: 790, protein: 48.0, carbs: 80.0, fat: 25.5))
  end

  shared_examples "a protected completion endpoint" do |path_for|
    it "returns 404 for another user's row" do
      foreign = path_for.call(self, :foreign)
      put foreign, headers: headers, as: :json
      expect(response).to have_http_status(:not_found)
      delete foreign, headers: headers, as: :json
      expect(response).to have_http_status(:not_found)
      expect(Completion.count).to eq(0)
    end

    it "returns 404 for a missing row" do
      put path_for.call(self, :missing), headers: headers, as: :json
      expect(response).to have_http_status(:not_found)
    end

    it "returns 401 without a token" do
      put path_for.call(self, :own), as: :json
      expect(response).to have_http_status(:unauthorized)
      delete path_for.call(self, :own), as: :json
      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "PUT|DELETE /v1/session-exercises/:id/completion" do
    it "marks the exercise and reports the session state" do
      put "/v1/session-exercises/#{first.id}/completion", headers: headers, as: :json

      expect(response).to have_http_status(:ok)
      expect(body).to include("session_exercise_id" => first.id, "completed" => true)
      expect(body["completed_at"]).to be_present
      expect(body["session"]).to eq("id" => session.id, "completed" => false, "completed_at" => nil)
    end

    it "is idempotent" do
      2.times { put "/v1/session-exercises/#{first.id}/completion", headers: headers, as: :json }

      expect(response).to have_http_status(:ok)
      expect(body["completed"]).to be true
      expect(user.completions.where(kind: "exercise").count).to eq(1)
    end

    it "completes the session when the last exercise is marked, and reopens it on unmark" do
      put "/v1/session-exercises/#{first.id}/completion", headers: headers, as: :json
      put "/v1/session-exercises/#{second.id}/completion", headers: headers, as: :json
      expect(body["session"]).to include("id" => session.id, "completed" => true)

      delete "/v1/session-exercises/#{second.id}/completion", headers: headers, as: :json

      expect(response).to have_http_status(:ok)
      expect(body).to include("completed" => false, "completed_at" => nil)
      expect(body["session"]).to include("completed" => false)
    end

    it "DELETE on a not-completed exercise returns completed false" do
      delete "/v1/session-exercises/#{first.id}/completion", headers: headers, as: :json

      expect(response).to have_http_status(:ok)
      expect(body).to include("session_exercise_id" => first.id, "completed" => false, "completed_at" => nil)
    end

    it_behaves_like "a protected completion endpoint", lambda { |ctx, which|
      id = { own: ctx.first.id, foreign: ctx.create(:session_exercise).id, missing: SecureRandom.uuid }[which]
      "/v1/session-exercises/#{id}/completion"
    }
  end

  describe "PUT|DELETE /v1/sessions/:id/completion" do
    it "marks the session by hand without touching its exercises" do
      put "/v1/sessions/#{session.id}/completion", headers: headers, as: :json

      expect(response).to have_http_status(:ok)
      expect(body).to include("session_id" => session.id, "completed" => true)
      expect(body["completed_at"]).to be_present
      expect(user.completions.pluck(:kind)).to eq([ "session" ])
    end

    it "is idempotent and DELETE unmarks it (twice is fine)" do
      2.times { put "/v1/sessions/#{session.id}/completion", headers: headers, as: :json }
      expect(user.completions.count).to eq(1)

      2.times { delete "/v1/sessions/#{session.id}/completion", headers: headers, as: :json }

      expect(response).to have_http_status(:ok)
      expect(body).to eq("session_id" => session.id, "completed" => false, "completed_at" => nil)
    end

    it "keeps a manually completed session when one of its exercises is unmarked" do
      put "/v1/sessions/#{session.id}/completion", headers: headers, as: :json
      put "/v1/session-exercises/#{first.id}/completion", headers: headers, as: :json
      delete "/v1/session-exercises/#{first.id}/completion", headers: headers, as: :json

      expect(body["session"]).to include("completed" => true)
    end

    it_behaves_like "a protected completion endpoint", lambda { |ctx, which|
      id = { own: ctx.session.id, foreign: ctx.create(:session).id, missing: SecureRandom.uuid }[which]
      "/v1/sessions/#{id}/completion"
    }
  end

  describe "PUT|DELETE /v1/meals/:id/completion" do
    it "marks the meal and returns the day intake against the plan target" do
      put "/v1/meals/#{breakfast.id}/completion", headers: headers, as: :json
      put "/v1/meals/#{lunch.id}/completion", headers: headers, as: :json

      expect(response).to have_http_status(:ok)
      expect(body).to include("meal_id" => lunch.id, "completed" => true)
      expect(body["intake"]).to eq(
        "day" => 1,
        "consumed" => { "kcal" => 1240, "protein" => 73.0, "carbs" => 135.0, "fat" => 37.5 },
        "target" => { "kcal" => 2350, "protein" => 160.0, "carbs" => 260.0, "fat" => 70.0 }
      )
    end

    it "is idempotent" do
      2.times { put "/v1/meals/#{breakfast.id}/completion", headers: headers, as: :json }

      expect(body["intake"]["consumed"]["kcal"]).to eq(450)
      expect(user.completions.count).to eq(1)
    end

    it "DELETE unmarks the meal and lowers the consumed intake" do
      put "/v1/meals/#{breakfast.id}/completion", headers: headers, as: :json
      delete "/v1/meals/#{breakfast.id}/completion", headers: headers, as: :json

      expect(response).to have_http_status(:ok)
      expect(body).to include("meal_id" => breakfast.id, "completed" => false, "completed_at" => nil)
      expect(body["intake"]["consumed"]).to eq("kcal" => 0, "protein" => 0.0, "carbs" => 0.0, "fat" => 0.0)
    end

    it "follows the current recipe after a substitution" do
      put "/v1/meals/#{breakfast.id}/completion", headers: headers, as: :json
      breakfast.update!(recipe: create(:recipe, kcal: 300, protein: 20.0, carbs: 30.0, fat: 10.0))
      put "/v1/meals/#{breakfast.id}/completion", headers: headers, as: :json

      expect(body["intake"]["consumed"]["kcal"]).to eq(300)
    end

    it_behaves_like "a protected completion endpoint", lambda { |ctx, which|
      id = { own: ctx.breakfast.id, foreign: ctx.create(:meal).id, missing: SecureRandom.uuid }[which]
      "/v1/meals/#{id}/completion"
    }
  end

  describe "plan details" do
    it "GET /v1/training-plans/:id exposes completed/completed_at on sessions and exercises" do
      put "/v1/session-exercises/#{first.id}/completion", headers: headers, as: :json
      put "/v1/session-exercises/#{second.id}/completion", headers: headers, as: :json

      get "/v1/training-plans/#{training_plan.id}", headers: headers

      session_json = body["sessions"].sole
      expect(session_json).to include("completed" => true)
      expect(session_json["completed_at"]).to be_present
      expect(session_json["exercises"].map { |e| e["completed"] }).to eq([ true, true ])
    end

    it "GET /v1/training-plans/:id reflects an unmark when the plan is reopened" do
      put "/v1/session-exercises/#{first.id}/completion", headers: headers, as: :json
      put "/v1/session-exercises/#{second.id}/completion", headers: headers, as: :json
      delete "/v1/session-exercises/#{first.id}/completion", headers: headers, as: :json

      get "/v1/training-plans/#{training_plan.id}", headers: headers

      session_json = body["sessions"].sole
      expect(session_json).to include("completed" => false, "completed_at" => nil)
      expect(session_json["exercises"].map { |e| [ e["session_exercise_id"], e["completed"] ] })
        .to eq([ [ first.id, false ], [ second.id, true ] ])
    end

    it "GET /v1/training-plans/:id does not leak another user's completions" do
      other = create(:user)
      create(:completion, user: other, kind: "session", entity_id: session.id, plan_id: training_plan.id)

      get "/v1/training-plans/#{training_plan.id}", headers: headers

      expect(body["sessions"].sole).to include("completed" => false)
    end

    it "GET /v1/nutrition-plans/:id loads the plan's completions in one query" do
      meals = Array.new(4) { |i| create(:meal, nutrition_plan: nutrition_plan, day: i + 1) }
      meals.each { |m| put "/v1/meals/#{m.id}/completion", headers: headers, as: :json }
      queries = []
      callback = ->(*, payload) { queries << payload[:sql] if payload[:sql].include?("\"completions\"") }

      ActiveSupport::Notifications.subscribed(callback, "sql.active_record") do
        get "/v1/nutrition-plans/#{nutrition_plan.id}", headers: headers
      end

      expect(response).to have_http_status(:ok)
      expect(body["meals"].map { |m| m["completed"] }).to all(be true)
      expect(queries.size).to eq(1)
    end

    it "GET /v1/training-plans/:id loads the plan's completions in one query" do
      3.times { |i| create(:session_exercise, session: create(:session, training_plan: training_plan, day: i + 3)) }
      queries = []
      callback = ->(*, payload) { queries << payload[:sql] if payload[:sql].include?("\"completions\"") }

      ActiveSupport::Notifications.subscribed(callback, "sql.active_record") do
        get "/v1/training-plans/#{training_plan.id}", headers: headers
      end

      expect(queries.size).to eq(1)
    end

    it "GET /v1/nutrition-plans/:id exposes completed per meal and intake_by_day for every meal day" do
      create(:meal, nutrition_plan: nutrition_plan, day: 3, recipe: create(:recipe, kcal: 500))
      put "/v1/meals/#{breakfast.id}/completion", headers: headers, as: :json
      lunch

      get "/v1/nutrition-plans/#{nutrition_plan.id}", headers: headers

      expect(body["meals"].to_h { |m| [ m["id"], m["completed"] ] })
        .to include(breakfast.id => true, lunch.id => false)
      expect(body["intake_by_day"].map { |d| d["day"] }).to eq([ 1, 3 ])
      expect(body["intake_by_day"].first["consumed"]["kcal"]).to eq(450)
      expect(body["intake_by_day"].last["consumed"]).to eq("kcal" => 0, "protein" => 0.0, "carbs" => 0.0, "fat" => 0.0)
      expect(body["intake_by_day"].first["target"]["kcal"]).to eq(2350)
    end

    it "keeps completion state out of the list endpoints" do
      training_plan
      get "/v1/training-plans", headers: headers

      # ends_on is the NUTRI-023 calendar field, origin/source_block_id the
      # NUTRI-048 trace; no completion state here.
      expect(body.first.keys).to contain_exactly("id", "starts_on", "ends_on", "week", "status", "origin",
                                                 "source_block_id")
    end
  end
end
