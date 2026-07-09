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
  end

  describe "POST /v1/nutrition-plans/generate" do
    it "generates a nutrition plan with macro targets" do
      post "/v1/nutrition-plans/generate", headers: headers, as: :json

      expect(response).to have_http_status(:created)
      expect(response.parsed_body["target_kcal"]).to be_positive
      expect(response.parsed_body["meals"]).to be_present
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
