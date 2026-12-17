# frozen_string_literal: true

require "rails_helper"

RSpec.describe "V1 plans", type: :request do
  let(:user) { create(:user) }
  let(:headers) { auth_header_for(user) }

  before do
    create(:profile, user: user, goal: "strength", sport: "strength",
                     level: "intermediate", days_per_week: 3, equipment: "gym")
    3.times { create(:exercise, type: "strength", sport: "strength", level: "intermediate", equipment: "gym") }
    5.times { |i| create(:recipe, kcal: 300 + (i * 80)) }
  end

  describe "POST /v1/training-plans/generate" do
    it "generates and persists a training plan" do
      post "/v1/training-plans/generate", headers: headers, as: :json

      expect(response).to have_http_status(:created)
      expect(response.parsed_body["sessions"]).to be_present
      expect(user.training_plans.count).to eq(1)
    end

    it "gives a coach-less athlete a generic plan for a sport the engine doesn't plan (201, NUTRI-108)" do
      user.profile.update!(sport: "boxing")

      post "/v1/training-plans/generate", headers: headers, as: :json

      expect(response).to have_http_status(:created)
      expect(response.parsed_body["sessions"].map { |s| s["type"] }.uniq).to eq([ "strength" ])
      expect(user.training_plans.count).to eq(1)
    end

    it "refuses a coached athlete whose sport the engine doesn't plan (422, NUTRI-049)" do
      user.profile.update!(sport: "boxing")
      create(:coach_client, :active, client: user, engine_plans: true)

      post "/v1/training-plans/generate", headers: headers, as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to include("Boxeo")
      expect(user.training_plans.count).to eq(0)
    end
  end

  describe "POST /v1/nutrition-plans/generate" do
    it "generates a nutrition plan with macro targets" do
      post "/v1/nutrition-plans/generate", headers: headers, as: :json

      expect(response).to have_http_status(:created)
      expect(response.parsed_body["target_kcal"]).to be_positive
      expect(response.parsed_body["meals"]).to be_present
    end

    it "includes an empty unfilled_meals when the profile has no diet/allergy restrictions" do
      post "/v1/nutrition-plans/generate", headers: headers, as: :json

      expect(response.parsed_body["unfilled_meals"]).to eq([])
    end

    it "reports unfilled_meals (NUTRI-022) when the diet/allergy filter leaves slots uncovered" do
      user.profile.update!(diet_prefs: %w[vegan])
      allow(Recipe).to receive(:published).and_return(Recipe.none)

      post "/v1/nutrition-plans/generate", headers: headers, as: :json

      expect(response).to have_http_status(:created)
      expect(response.parsed_body["unfilled_meals"]).not_to be_empty
      expect(response.parsed_body["unfilled_meals"].first).to include("day", "type")
    end
  end

  describe "GET /v1/training-plans" do
    it "lists the user's plans" do
      create(:training_plan, user: user)
      get "/v1/training-plans", headers: headers

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.size).to eq(1)
    end
  end
end
