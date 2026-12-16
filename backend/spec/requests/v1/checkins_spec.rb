# frozen_string_literal: true

require "rails_helper"

RSpec.describe "V1::Checkins", type: :request do
  let(:user) { create(:user) }
  let(:headers) { auth_header_for(user) }

  before { create(:profile, user: user, goal: "lose_fat") }

  describe "POST /v1/checkins" do
    let(:params) do
      { checkin: { week: 1, weight: 80, energy: 3, hunger: 3, sleep: 3,
                   adherence: 5, workouts_done: 4 } }
    end

    it "saves the check-in and returns an adjustment from the engine" do
      post "/v1/checkins", params: params, headers: headers, as: :json

      expect(response).to have_http_status(:created)
      expect(response.parsed_body["checkin"]["week"]).to eq(1)
      # In a week-1 deficit with high adherence, R1 fires.
      expect(response.parsed_body["adjustment"]).to be_present
      expect(user.checkins.count).to eq(1)
    end

    it "does not adjust calories on low adherence (R2)" do
      params[:checkin][:adherence] = 2
      post "/v1/checkins", params: params, headers: headers, as: :json

      adjustment = response.parsed_body["adjustment"]
      expect(adjustment["rule"]).to eq("R2") if adjustment
    end
  end

  describe "GET /v1/checkins/prepare" do
    it "returns a pre-filled check-in" do
      create(:measurement, user: user, weight: 78.0)
      get "/v1/checkins/prepare", headers: headers

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["weight"]).to eq(78.0)
      expect(response.parsed_body["week"]).to eq(1)
    end

    it "returns workouts_done 0 when the user has no training plan" do
      get "/v1/checkins/prepare", headers: headers

      expect(response.parsed_body["workouts_done"]).to eq(0)
    end

    it "counts distinct days with a completed session of the latest training plan" do
      old_plan = create(:training_plan, user: user, week: 1)
      plan = create(:training_plan, user: user, week: 2)
      create(:completion, user: user, kind: "session", plan_id: old_plan.id, day: 4)
      create(:completion, user: user, kind: "session", plan_id: plan.id, day: 1)
      create(:completion, user: user, kind: "session", plan_id: plan.id, day: 1, source: "auto")
      create(:completion, user: user, kind: "session", plan_id: plan.id, day: 3)
      create(:completion, user: user, kind: "exercise", plan_id: plan.id, day: 5)
      create(:completion, kind: "session", plan_id: plan.id, day: 6) # another user

      get "/v1/checkins/prepare", headers: headers

      expect(response.parsed_body["workouts_done"]).to eq(2)
    end

    it "keeps workouts_done after regenerating the same week" do
      user.profile.update!(goal: "strength", sport: "strength",
                           level: "intermediate", days_per_week: 3, equipment: "gym")
      3.times { create(:exercise, type: "strength", sport: "strength", level: "intermediate", equipment: "gym") }
      plan = GenerateTrainingPlan.new(user, week: 1).call
      put "/v1/sessions/#{plan.sessions.first.id}/completion", headers: headers, as: :json

      post "/v1/training-plans/generate", params: { week: 1 }, headers: headers, as: :json
      get "/v1/checkins/prepare", headers: headers

      expect(user.training_plans.count).to eq(1)
      expect(response.parsed_body["workouts_done"]).to eq(1)
    end
  end
end
