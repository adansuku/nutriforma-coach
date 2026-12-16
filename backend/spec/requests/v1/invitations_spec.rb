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

    it "creates nothing when the email is already a member" do
      expect do
        post org_path, params: { invitation: { email: owner.email, role: "coach" } },
                       headers: auth_header_for(owner), as: :json
      end.not_to change(Invitation, :count)
    end

    it "lets the owner re-invite someone who was removed" do
      removed = create(:membership, :assistant, organization: organization, user: create(:user, email: "gone@test.com"))
      delete "/v1/organizations/#{organization.id}/memberships/#{removed.id}", headers: auth_header_for(owner)

      post org_path, params: { invitation: { email: "gone@test.com", role: "assistant" } },
                     headers: auth_header_for(owner), as: :json

      expect(response).to have_http_status(:created)
    end

    it "returns 422 for an invalid email and creates nothing" do
      expect do
        post org_path, params: { invitation: { email: "not-an-email", role: "coach" } },
                       headers: auth_header_for(owner), as: :json
      end.not_to change(Invitation, :count)

      expect(response).to have_http_status(:unprocessable_content)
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

    {
      revoked: "La invitación ha sido revocada",
      expired: "La invitación ha caducado"
    }.each do |trait, message|
      it "returns 422 and changes nothing for a #{trait} invitation" do
        invitation = create(:invitation, trait, organization: organization)

        expect { delete "#{org_path}/#{invitation.id}", headers: auth_header_for(owner) }
          .not_to(change { invitation.reload.attributes })

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body["error"]).to eq(message)
      end
    end

    it "makes the revoked token unusable" do
      invitation = create(:invitation, organization: organization, email: "ana@test.com")
      delete "#{org_path}/#{invitation.id}", headers: auth_header_for(owner)

      post "/v1/invitations/#{invitation.token}/accept",
           headers: auth_header_for(create(:user, email: "ana@test.com")), as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to eq("La invitación ha sido revocada")
      expect(organization.memberships.count).to eq(1)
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

    it "shows the status of a revoked or used invitation, never the token" do
      revoked = create(:invitation, :revoked, organization: organization)
      used = create(:invitation, :accepted, organization: organization)

      get "/v1/invitations/#{revoked.token}"
      expect(response.parsed_body["status"]).to eq("revoked")
      expect(response.body).not_to include(revoked.token)

      get "/v1/invitations/#{used.token}"
      expect(response.parsed_body["status"]).to eq("accepted")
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

    it "leaves the invitation pending and the user an athlete when the email does not match" do
      stranger = create(:user, email: "other@test.com")

      accept(as: stranger)

      expect(response).to have_http_status(:unprocessable_content)
      expect(invitation.reload.status).to eq("pending")
      expect(stranger.reload.role).to eq("athlete")
    end

    it "keeps a failed acceptance from touching the user or the invitation (expired)" do
      expired = create(:invitation, :expired, organization: organization, email: "ana@test.com")

      accept(expired)

      expect(response).to have_http_status(:unprocessable_content)
      expect(expired.reload).to have_attributes(accepted_at: nil, accepted_by_id: nil)
      expect(invitee.reload.role).to eq("athlete")
    end

    it "adds a second organization to a coach who already owns one" do
      own = create(:membership, :owner, user: invitee)

      accept

      expect(response).to have_http_status(:created)
      expect(invitee.memberships.reload.pluck(:organization_id, :role))
        .to contain_exactly([ own.organization_id, "owner" ], [ organization.id, "assistant" ])
    end

    it "does not reveal the token to the invitee in the acceptance response" do
      accept

      expect(response.body).not_to include(invitation.token)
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

    it "keeps the existing role and the invitation pending when the user is already a member" do
      existing = create(:membership, :owner, organization: organization, user: invitee)

      expect { accept }.not_to change(Membership, :count)

      expect(existing.reload.role).to eq("owner")
      expect(invitation.reload.status).to eq("pending")
    end
  end
end
