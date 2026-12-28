# frozen_string_literal: true

require "rails_helper"

RSpec.describe "V1::Auth", type: :request do
  describe "POST /v1/auth/register" do
    let(:params) { { user: { email: "new@test.com", password: "password123", name: "New", consent: true } } }

    it "creates a user and returns it with a JWT" do
      post "/v1/auth/register", params: params, as: :json

      expect(response).to have_http_status(:created)
      expect(response.parsed_body.dig("user", "email")).to eq("new@test.com")
      expect(response.parsed_body.dig("user", "subscription")).to eq("free")
      expect(response.headers["Authorization"]).to be_present
    end

    it "records the consent and the optional medical-notice acceptance (NUTRI-034)" do
      accepted = "2026-12-18T09:30:00Z"
      post "/v1/auth/register",
           params: { user: params[:user].merge(disclaimer_version: 1, disclaimer_accepted_at: accepted) }, as: :json

      user = User.find_by!(email: "new@test.com")
      expect(user.consented_at).to be_within(5.seconds).of(Time.current)
      expect(user.disclaimer_version).to eq(1)
      expect(user.disclaimer_accepted_at).to eq(Time.zone.parse(accepted))
      expect(response.parsed_body["user"]).to include("disclaimer_version" => 1)
      expect(response.parsed_body["user"]["consented_at"]).to be_present
    end

    it "returns 422 with an i18n message and creates nothing without consent (NUTRI-034)" do
      [ nil, false, "false", "" ].each do |value|
        user = params[:user].except(:consent)
        user = user.merge(consent: value) unless value.nil?

        expect { post "/v1/auth/register", params: { user: user }, as: :json }.not_to change(User, :count)

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body["error"]).to eq(I18n.t("users.errors.consent_required"))
      end
    end

    it "returns 422 for a medical-notice version that is not a valid integer (NUTRI-034)" do
      [ 0, 99_999_999_999, "x" ].each do |version|
        expect { post "/v1/auth/register", params: { user: params[:user].merge(disclaimer_version: version) }, as: :json }
          .not_to change(User, :count)
        expect(response).to have_http_status(:unprocessable_content)
      end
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

    it "keeps the athlete user shape: exactly the contract keys" do
      post "/v1/auth/register", params: params, as: :json

      expect(response.parsed_body["user"].keys)
        .to contain_exactly("id", "email", "name", "role", "subscription", "memberships", "coach", "consented_at", "disclaimer_version",
                          "disclaimer_accepted_at", "created_at")
      expect(response.parsed_body.dig("user", "coach")).to be_nil
    end

    it "accepts an explicit athlete role" do
      post "/v1/auth/register", params: { user: params[:user].merge(role: "athlete") }, as: :json

      expect(response).to have_http_status(:created)
      expect(response.parsed_body.dig("user", "role")).to eq("athlete")
    end

    it "ignores organization_name for an athlete (no organization is created)" do
      expect do
        post "/v1/auth/register", params: { user: params[:user].merge(organization_name: "Sneaky Org") }, as: :json
      end.not_to change(Organization, :count)

      expect(response).to have_http_status(:created)
      expect(response.parsed_body["user"]).to include("role" => "athlete", "memberships" => [])
    end

    it "creates nothing when a coach registration fails (duplicate email)" do
      create(:user, email: "new@test.com")

      expect do
        post "/v1/auth/register", params: { user: params[:user].merge(role: "coach") }, as: :json
      end.not_to change(Organization, :count)

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "registers a coach with an invitation: owner of their own organization and member of the inviting one" do
      invitation = create(:invitation, email: "new@test.com", role: "coach")

      post "/v1/auth/register",
           params: { user: params[:user].merge(role: "coach", organization_name: "Mine", invitation_token: invitation.token) },
           as: :json

      expect(response).to have_http_status(:created)
      expect(response.parsed_body.dig("user", "memberships").map { |m| m.slice("organization_name", "role") })
        .to contain_exactly({ "organization_name" => "Mine", "role" => "owner" },
                            { "organization_name" => invitation.organization.name, "role" => "coach" })
    end

    it "returns 422 and creates nothing for a revoked invitation" do
      invitation = create(:invitation, :revoked, email: "new@test.com")

      expect do
        post "/v1/auth/register", params: { user: params[:user].merge(invitation_token: invitation.token) }, as: :json
      end.not_to change(User, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to eq("La invitación ha sido revocada")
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

  describe "PATCH /v1/auth/register (Devise account update)" do
    it "cannot be used to self-assign the coach role after registration" do
      user = create(:user, password: "password123")

      patch "/v1/auth/register", params: { user: { role: "coach", current_password: "password123" } },
                                 headers: auth_header_for(user), as: :json

      expect(user.reload.role).to eq("athlete")
    end
  end

  describe "DELETE /v1/auth/register (Devise account deletion)" do
    it "refuses to delete the last owner of an organization, which would leave it without owner" do
      owner = create(:membership, :owner)
      member = create(:membership, :assistant, organization: owner.organization)

      expect { delete "/v1/auth/register", headers: auth_header_for(owner.user), as: :json }
        .not_to change(User, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to eq("La organización debe tener al menos un propietario")
      expect(owner.organization.memberships.owners.pluck(:id)).to eq([ owner.id ])
      expect(Membership.exists?(member.id)).to be(true)
    end

    it "still lets an owner delete their account when another owner remains" do
      owner = create(:membership, :owner)
      create(:membership, :owner, organization: owner.organization)

      delete "/v1/auth/register", headers: auth_header_for(owner.user), as: :json

      expect(response).to have_http_status(:no_content)
      expect(User.exists?(owner.user_id)).to be(false)
    end

    it "still lets an athlete delete their account" do
      user = create(:user)

      delete "/v1/auth/register", headers: auth_header_for(user), as: :json

      expect(response).to have_http_status(:no_content)
      expect(User.exists?(user.id)).to be(false)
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
