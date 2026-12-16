# frozen_string_literal: true

require "rails_helper"

RSpec.describe "V1::Coach", type: :request do
  let(:organization) { create(:organization, name: "Ana Training") }
  let(:coach) { create(:user, :coach, name: "Ana") }
  let(:user) { create(:user, email: "luis@test.com") }

  describe "GET /v1/coach" do
    it "returns no coach and no invitations for a solo athlete" do
      get "/v1/coach", headers: auth_header_for(user)

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to eq("coach" => nil, "pending_invitations" => [])
    end

    it "returns the active coach and the open invitations sent to my email" do
      link = create(:coach_client, :active, organization: organization, coach: coach, client: user, engine_plans: true)
      pending = create(:coach_client, organization: organization, coach: coach, email: "luis@test.com")
      create(:coach_client, :expired, organization: organization, coach: coach, email: "luis@test.com")
      create(:coach_client, :archived, organization: organization, coach: coach, email: "luis@test.com")
      create(:coach_client, organization: organization, coach: coach, email: "someone@else.com")
      create(:coach_client, organization: organization, coach: coach)

      get "/v1/coach", headers: auth_header_for(user)

      expect(response.parsed_body).to eq(
        "coach" => { "id" => link.id, "coach_name" => "Ana", "organization_name" => "Ana Training",
                     "engine_plans" => true, "since" => link.accepted_at.iso8601 },
        "pending_invitations" => [
          { "code" => pending.code, "coach_name" => "Ana", "organization_name" => "Ana Training",
            "expires_at" => pending.expires_at.iso8601 }
        ]
      )
    end

    it "requires authentication" do
      get "/v1/coach"

      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "DELETE /v1/coach" do
    it "unlinks the active coach (archives the link)" do
      link = create(:coach_client, :active, organization: organization, coach: coach, client: user)

      delete "/v1/coach", headers: auth_header_for(user)

      expect(response).to have_http_status(:no_content)
      expect(link.reload).to be_archived
      expect(link.archived_at).to be_present

      get "/v1/users/me", headers: auth_header_for(user)
      expect(response.parsed_body["coach"]).to be_nil
    end

    it "returns 404 without an active coach" do
      create(:coach_client, :active, :archived, client: user)

      delete "/v1/coach", headers: auth_header_for(user)

      expect(response).to have_http_status(:not_found)
    end

    it "never touches another user's link" do
      other = create(:coach_client, :active, organization: organization, coach: coach)

      delete "/v1/coach", headers: auth_header_for(coach)

      expect(response).to have_http_status(:not_found)
      expect(other.reload).to be_active
    end
  end

  describe "GET /v1/users/me" do
    it "includes the coach object" do
      link = create(:coach_client, :active, organization: organization, coach: coach, client: user)

      get "/v1/users/me", headers: auth_header_for(user)

      expect(response.parsed_body["coach"]).to eq(
        "id" => link.id, "coach_name" => "Ana", "organization_name" => "Ana Training",
        "engine_plans" => false, "since" => link.accepted_at.iso8601
      )
    end
  end
end
