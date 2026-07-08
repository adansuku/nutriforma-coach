# frozen_string_literal: true

require "rails_helper"

RSpec.describe "V1::Users", type: :request do
  describe "GET /v1/users/me" do
    let(:user) { create(:user) }

    it "returns the authenticated user" do
      get "/v1/users/me", headers: auth_header_for(user)

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["id"]).to eq(user.id)
      expect(response.parsed_body["email"]).to eq(user.email)
    end

    it "returns 401 without a token" do
      get "/v1/users/me"

      expect(response).to have_http_status(:unauthorized)
    end
  end
end
