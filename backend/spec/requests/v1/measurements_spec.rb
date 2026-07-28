# frozen_string_literal: true

require "rails_helper"

RSpec.describe "V1 measurements", type: :request do
  let(:user) { create(:user) }
  let(:headers) { auth_header_for(user) }

  describe "GET /v1/measurements" do
    it "lists only the authenticated user's measurements" do
      create(:measurement, user: user, weight: 78.4)
      other_user = create(:user)
      create(:measurement, user: other_user, weight: 90.0)

      get "/v1/measurements", headers: headers

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.size).to eq(1)
      expect(response.parsed_body.first["weight"]).to eq(78.4)
    end
  end

  describe "POST /v1/measurements" do
    it "creates a measurement for the authenticated user" do
      post "/v1/measurements", params: { measurement: { date: "2026-01-12", weight: 79.0 } },
                                headers: headers, as: :json

      expect(response).to have_http_status(:created)
      expect(user.measurements.count).to eq(1)
    end

    it "never creates a measurement for another user" do
      user_a = user
      user_b = create(:user)

      post "/v1/measurements", params: { measurement: { date: "2026-01-12", weight: 79.0 } },
                                headers: auth_header_for(user_a), as: :json

      expect(response).to have_http_status(:created)
      expect(user_b.measurements.count).to eq(0)
      expect(user_a.measurements.count).to eq(1)
    end
  end
end
