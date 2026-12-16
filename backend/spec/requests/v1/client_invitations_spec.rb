# frozen_string_literal: true

require "rails_helper"

RSpec.describe "V1::ClientInvitations", type: :request do
  let(:organization) { create(:organization, name: "Ana Training") }
  let(:coach) { create(:membership, organization: organization, role: "coach", user: create(:user, :coach, name: "Ana")).user }
  let(:link) { create(:coach_client, organization: organization, coach: coach, email: "luis@test.com") }

  describe "GET /v1/client-invitations/:code (public preview)" do
    it "returns the preview without authentication, in any case" do
      get "/v1/client-invitations/#{link.code.downcase}"

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to eq(
        "coach_name" => "Ana", "organization_name" => "Ana Training", "email" => "luis@test.com",
        "status" => "invited", "expires_at" => link.expires_at.iso8601
      )
    end

    it "shows expired, active and archived statuses" do
      expired = create(:coach_client, :expired, organization: organization, coach: coach)
      active = create(:coach_client, :active, organization: organization, coach: coach)
      archived = create(:coach_client, :archived, organization: organization, coach: coach)

      { expired => "expired", active => "active", archived => "archived" }.each do |l, status|
        get "/v1/client-invitations/#{l.code}"
        expect(response.parsed_body["status"]).to eq(status)
      end
    end

    it "returns 404 for an unknown code" do
      get "/v1/client-invitations/NOPE2345"

      expect(response).to have_http_status(:not_found)
      expect(response.parsed_body["error"]).to eq(I18n.t("errors.not_found"))
    end
  end

  describe "POST /v1/client-invitations/:code/accept" do
    let(:user) { create(:user, email: "luis@test.com") }

    def accept(code = link.code, as: user)
      post "/v1/client-invitations/#{code}/accept", headers: auth_header_for(as), as: :json
    end

    it "makes the user the coach's client and returns the coach object" do
      accept(link.code.downcase)

      expect(response).to have_http_status(:created)
      expect(response.parsed_body).to eq(
        "coach" => { "id" => link.id, "coach_name" => "Ana", "organization_name" => "Ana Training",
                     "engine_plans" => false, "since" => link.reload.accepted_at.iso8601 }
      )
      expect(link).to have_attributes(status: "active", client_id: user.id)
    end

    it "requires authentication" do
      post "/v1/client-invitations/#{link.code}/accept", as: :json

      expect(response).to have_http_status(:unauthorized)
    end

    it "returns 404 for an unknown code" do
      accept("NOPE2345")

      expect(response).to have_http_status(:not_found)
    end

    {
      "expired" => [ ->(l, _u) { l.update!(expires_at: 1.minute.ago) }, "La invitación ha caducado" ],
      "already used" => [ ->(l, _u) { l.update!(status: "active", client: create(:user)) }, "Esta invitación ya no está disponible" ],
      "revoked" => [ ->(l, _u) { l.update!(status: "archived") }, "Esta invitación ya no está disponible" ],
      "for another email" => [ ->(l, _u) { l.update!(email: "other@test.com") }, "La invitación es para otro email" ],
      "accepted by a member of the organization" => [
        ->(l, u) { create(:membership, organization: l.organization, user: u, role: "assistant") },
        "Eres miembro de esta organización: no puedes ser su cliente"
      ],
      "accepted by someone who already has a coach" => [
        ->(_l, u) { create(:coach_client, :active, client: u) },
        "Ya tienes un entrenador. Desvincúlate antes de aceptar otro"
      ]
    }.each do |name, (setup, message)|
      it "returns 422 when #{name}" do
        instance_exec(link, user, &setup)

        expect { accept }.not_to(change { CoachClient.active.where(client_id: user.id).pluck(:id) })
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body["error"]).to eq(message)
      end
    end
  end

  describe "POST /v1/auth/register with invitation_code" do
    let(:params) { { user: { email: "luis@test.com", password: "password123", name: "Luis" } } }

    it "registers an athlete who is already the coach's client" do
      post "/v1/auth/register", params: { user: params[:user].merge(invitation_code: link.code) }, as: :json

      expect(response).to have_http_status(:created)
      expect(response.parsed_body["user"]).to include("role" => "athlete")
      expect(response.parsed_body.dig("user", "coach")).to include("id" => link.id, "coach_name" => "Ana",
                                                                   "organization_name" => "Ana Training")
      expect(response.headers["Authorization"]).to be_present
    end

    it "returns 422 and creates nothing for an unknown code" do
      expect do
        post "/v1/auth/register", params: { user: params[:user].merge(invitation_code: "NOPE2345") }, as: :json
      end.not_to change(User, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to eq("El código de invitación no es válido")
    end

    it "returns 422 and creates nothing for another email's invitation" do
      link.update!(email: "other@test.com")

      expect do
        post "/v1/auth/register", params: { user: params[:user].merge(invitation_code: link.code) }, as: :json
      end.not_to change(User, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(link.reload).to be_invited
    end
  end
end
