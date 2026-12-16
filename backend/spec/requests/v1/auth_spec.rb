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

    it "registers an athlete by default, with role and empty memberships (NUTRI-043)" do
      post "/v1/auth/register", params: params, as: :json

      expect(response.parsed_body["user"]).to include("role" => "athlete", "memberships" => [])
      expect(Organization.count).to eq(0)
    end

    it "registers a coach with a default-named organization" do
      post "/v1/auth/register", params: { user: params[:user].merge(role: "coach") }, as: :json

      expect(response).to have_http_status(:created)
      user = response.parsed_body["user"]
      expect(user["role"]).to eq("coach")
      expect(user["memberships"]).to match([ hash_including("organization_name" => "Organización de New", "role" => "owner") ])
    end

    it "returns 422 with an i18n message for a role that is not self-assignable" do
      expect do
        post "/v1/auth/register", params: { user: params[:user].merge(role: "owner") }, as: :json
      end.not_to change(User, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to include("Tipo de cuenta")
    end

    it "returns 422 (not 500) for a non-scalar role" do
      post "/v1/auth/register", params: { user: params[:user].merge(role: { "admin" => true }) }, as: :json

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "returns 422 and creates nothing for an unknown invitation token" do
      expect do
        post "/v1/auth/register", params: { user: params[:user].merge(invitation_token: "nope") }, as: :json
      end.not_to change(User, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to eq("La invitación no es válida")
    end

    it "returns 422 and creates nothing when the invitation is for another email" do
      invitation = create(:invitation, email: "someone@test.com")

      expect do
        post "/v1/auth/register", params: { user: params[:user].merge(invitation_token: invitation.token) }, as: :json
      end.not_to change(User, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to eq("La invitación es para otro email")
    end
  end

  describe "POST /v1/auth/login" do
    let!(:user) { create(:user, email: "adan@test.com", password: "password123") }

    it "signs in with valid credentials and returns a JWT" do
      post "/v1/auth/login", params: { user: { email: "adan@test.com", password: "password123" } }, as: :json

      expect(response).to have_http_status(:ok)
      expect(response.headers["Authorization"]).to be_present
      expect(response.parsed_body["user"]).to include("role" => "athlete", "memberships" => [])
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
