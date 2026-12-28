# frozen_string_literal: true

require "rails_helper"

RSpec.describe "V1 phases", type: :request do
  let(:user) { create(:user) }
  let(:headers) { auth_header_for(user) }
  let(:profile) { create(:profile, user: user) }
  let(:goal) { create(:goal, profile: profile) }

  describe "GET /v1/profiles/goals/:goal_id/phases" do
    it "lists the phases of the user's own goal" do
      create(:phase, goal: goal, phase_type: "base")
      get "/v1/profiles/goals/#{goal.id}/phases", headers: headers

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.size).to eq(1)
      expect(response.parsed_body.first["phase_type"]).to eq("base")
    end

    it "returns 404 when the goal does not belong to the user" do
      other_goal = create(:goal, profile: create(:profile, user: create(:user)))

      get "/v1/profiles/goals/#{other_goal.id}/phases", headers: headers

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET /v1/profiles/goals/:goal_id/phases/:id" do
    it "shows a phase of the user's own goal" do
      phase = create(:phase, goal: goal)
      get "/v1/profiles/goals/#{goal.id}/phases/#{phase.id}", headers: headers

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["id"]).to eq(phase.id)
    end
  end
end
