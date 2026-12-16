# frozen_string_literal: true

require "rails_helper"

RSpec.describe "V1::Auth", type: :request do
  describe "POST /v1/auth/register" do
    let(:params) { { user: { email: "new@test.com", password: "password123", name: "New" } } }

    it "creates a user and returns it with a JWT" do
      post "/v1/auth/register", params: params, as: :json

      expect(response).to have_http_status(:created)
      expect(response.parsed_body.dig("user", "email")).to eq("new@test.com")
      expect(response.parsed_body.dig("user", "subscription")).to eq("free")
      expect(response.headers["Authorization"]).to be_present
    end

    it "rejects a duplicate email" do
      create(:user, email: "new@test.com")
      post "/v1/auth/register", params: params, as: :json

      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  describe "POST /v1/auth/login" do
    let!(:user) { create(:user, email: "adan@test.com", password: "password123") }

    it "signs in with valid credentials and returns a JWT" do
      post "/v1/auth/login", params: { user: { email: "adan@test.com", password: "password123" } }, as: :json

      expect(response).to have_http_status(:ok)
      expect(response.headers["Authorization"]).to be_present
    end

    it "returns 401 with wrong password" do
      post "/v1/auth/login", params: { user: { email: "adan@test.com", password: "wrong" } }, as: :json

      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "DELETE /v1/auth/logout" do
    let!(:user) { create(:user, email: "adan@test.com", password: "password123") }

    it "revokes the token and returns 204" do
      post "/v1/auth/login", params: { user: { email: "adan@test.com", password: "password123" } }, as: :json
      token = response.headers["Authorization"]

      delete "/v1/auth/logout", headers: { "Authorization" => token }, as: :json

      expect(response).to have_http_status(:no_content)
    end
  end
end
