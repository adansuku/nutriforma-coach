# frozen_string_literal: true

require "rails_helper"

RSpec.describe "V1::Invitations", type: :request do
  let(:organization) { create(:organization, name: "Club Norte") }
  let!(:owner_membership) { create(:membership, :owner, organization: organization) }
  let(:owner) { owner_membership.user }
  let(:org_path) { "/v1/organizations/#{organization.id}/invitations" }

  describe "POST /v1/organizations/:organization_id/invitations" do
    it "creates an invitation and returns its token to the owner" do
      post org_path, params: { invitation: { email: "Ana@Test.com", role: "assistant" } },
                     headers: auth_header_for(owner), as: :json

      expect(response).to have_http_status(:created)
      body = response.parsed_body
      expect(body).to include("email" => "ana@test.com", "role" => "assistant", "status" => "pending",
                              "organization_id" => organization.id, "invited_by_id" => owner.id)
      expect(body["token"]).to eq(Invitation.find(body["id"]).token)
      expect(Time.iso8601(body["expires_at"])).to be_within(1.minute).of(7.days.from_now)
    end

    it "accepts a flat body" do
      post org_path, params: { email: "flat@test.com", role: "coach" }, headers: auth_header_for(owner), as: :json

      expect(response).to have_http_status(:created)
    end

    it "revokes and replaces an existing pending invitation for the same email" do
      previous = create(:invitation, organization: organization, email: "ana@test.com")

      post org_path, params: { invitation: { email: "ana@test.com", role: "coach" } },
                     headers: auth_header_for(owner), as: :json

      expect(response).to have_http_status(:created)
      expect(previous.reload.status).to eq("revoked")
      expect(organization.invitations.pending.pluck(:role)).to eq([ "coach" ])
    end

    it "returns 422 for an email that is already a member" do
      post org_path, params: { invitation: { email: owner.email.upcase, role: "coach" } },
                     headers: auth_header_for(owner), as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to include("ya pertenece a un miembro")
    end

    it "returns 422 (not 500) for a non-scalar role" do
      post org_path, params: { invitation: { email: "ana@test.com", role: { "x" => 1 } } },
                     headers: auth_header_for(owner), as: :json

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "returns 422 for the owner role (only coach or assistant can be invited)" do
      post org_path, params: { invitation: { email: "ana@test.com", role: "owner" } },
                     headers: auth_header_for(owner), as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to include("El rol")
    end
  end

  describe "GET /v1/organizations/:organization_id/invitations" do
    it "lists only the pending invitations" do
      pending = create(:invitation, organization: organization)
      create(:invitation, :expired, organization: organization)
      create(:invitation, :revoked, organization: organization)
      create(:invitation, :accepted, organization: organization)

      get org_path, headers: auth_header_for(owner)

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.pluck("id")).to eq([ pending.id ])
    end
  end

  describe "DELETE /v1/organizations/:organization_id/invitations/:id" do
    it "revokes the invitation (the row is kept)" do
      invitation = create(:invitation, organization: organization)

      delete "#{org_path}/#{invitation.id}", headers: auth_header_for(owner)

      expect(response).to have_http_status(:no_content)
      expect(invitation.reload.status).to eq("revoked")
    end

    it "returns 422 for an invitation already used" do
      invitation = create(:invitation, :accepted, organization: organization)

      delete "#{org_path}/#{invitation.id}", headers: auth_header_for(owner)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to eq("La invitación ya se ha usado")
    end
  end

  describe "GET /v1/invitations/:token (public preview)" do
    it "returns the preview without authentication and without the token" do
      invitation = create(:invitation, organization: organization, email: "ana@test.com", role: "coach")

      get "/v1/invitations/#{invitation.token}"

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to eq(
        "organization_name" => "Club Norte", "role" => "coach", "email" => "ana@test.com",
        "status" => "pending", "expires_at" => invitation.expires_at.iso8601
      )
    end

    it "shows the status of an expired invitation" do
      invitation = create(:invitation, :expired, organization: organization)

      get "/v1/invitations/#{invitation.token}"

      expect(response.parsed_body["status"]).to eq("expired")
    end

    it "returns 404 for an unknown token" do
      get "/v1/invitations/unknown-token"

      expect(response).to have_http_status(:not_found)
      expect(response.parsed_body["error"]).to eq(I18n.t("errors.not_found"))
    end
  end

  describe "POST /v1/invitations/:token/accept" do
    let(:invitee) { create(:user, email: "ana@test.com") }
    let(:invitation) { create(:invitation, organization: organization, email: "ana@test.com", role: "assistant") }

    def accept(inv = invitation, as: invitee)
      post "/v1/invitations/#{inv.token}/accept", headers: auth_header_for(as), as: :json
    end

    it "joins the organization, returns the membership and organization, and makes the user a coach" do
      accept

      expect(response).to have_http_status(:created)
      expect(response.parsed_body["membership"]).to include("role" => "assistant", "organization_id" => organization.id)
      expect(response.parsed_body["organization"]).to include("id" => organization.id, "name" => "Club Norte", "role" => "assistant")
      expect(invitee.reload.role).to eq("coach")
      expect(invitation.reload).to have_attributes(status: "accepted", accepted_by_id: invitee.id)
    end

    it "requires authentication" do
      post "/v1/invitations/#{invitation.token}/accept", as: :json

      expect(response).to have_http_status(:unauthorized)
    end

    it "returns 404 for an unknown token" do
      post "/v1/invitations/nope/accept", headers: auth_header_for(invitee), as: :json

      expect(response).to have_http_status(:not_found)
    end

    {
      expired: "La invitación ha caducado",
      revoked: "La invitación ha sido revocada",
      accepted: "La invitación ya se ha usado"
    }.each do |trait, message|
      it "returns 422 for a #{trait} invitation" do
        inv = create(:invitation, trait, organization: organization, email: "ana@test.com")

        expect { accept(inv) }.not_to change(Membership, :count)
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body["error"]).to eq(message)
      end
    end

    it "returns 422 when used a second time" do
      accept
      accept

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to eq("La invitación ya se ha usado")
    end

    it "returns 422 when the email does not match" do
      expect { accept(as: create(:user, email: "other@test.com")) }.not_to change(Membership, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to eq("La invitación es para otro email")
    end

    it "matches the email case-insensitively" do
      invitation.update_column(:email, "ANA@TEST.COM")

      accept

      expect(response).to have_http_status(:created)
    end

    it "returns 422 when the user is already a member" do
      create(:membership, organization: organization, user: invitee)

      accept

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to eq("Ya eres miembro de esta organización")
    end
  end
end
