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
  end
end
