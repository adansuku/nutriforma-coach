# frozen_string_literal: true

require "rails_helper"

RSpec.describe "V1::Memberships", type: :request do
  let(:organization) { create(:organization) }
  let!(:owner_membership) { create(:membership, :owner, organization: organization) }
  let(:owner) { owner_membership.user }
  let!(:assistant) { create(:membership, :assistant, organization: organization) }
  let(:path) { "/v1/organizations/#{organization.id}/memberships" }

  describe "GET" do
    it "lists the members with their user and role" do
      get path, headers: auth_header_for(assistant.user)

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.map { |m| [ m.dig("user", "email"), m["role"] ] })
        .to eq([ [ owner.email, "owner" ], [ assistant.user.email, "assistant" ] ])
      expect(response.parsed_body.first.keys).to contain_exactly("id", "organization_id", "role", "user", "created_at")
    end
  end

  describe "PATCH" do
    it "changes a member's role" do
      patch "#{path}/#{assistant.id}", params: { membership: { role: "coach" } }, headers: auth_header_for(owner), as: :json

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["role"]).to eq("coach")
    end

    it "accepts a flat body" do
      patch "#{path}/#{assistant.id}", params: { role: "coach" }, headers: auth_header_for(owner), as: :json

      expect(assistant.reload.role).to eq("coach")
    end

    it "returns 422 for an unknown role" do
      patch "#{path}/#{assistant.id}", params: { membership: { role: "athlete" } }, headers: auth_header_for(owner), as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to include("El rol")
    end

    it "returns 422 (not 500) for a non-scalar role" do
      patch "#{path}/#{assistant.id}", params: { membership: { role: { "x" => 1 } } }, headers: auth_header_for(owner), as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(assistant.reload.role).to eq("assistant")
    end

    it "returns 422 when demoting the last owner (even themself)" do
      patch "#{path}/#{owner_membership.id}", params: { membership: { role: "coach" } }, headers: auth_header_for(owner), as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to eq("La organización debe tener al menos un propietario")
      expect(owner_membership.reload.role).to eq("owner")
    end

    it "promotes a member to owner, who can then manage members; the demoted owner can no longer" do
      patch "#{path}/#{assistant.id}", params: { membership: { role: "owner" } }, headers: auth_header_for(owner), as: :json
      expect(response).to have_http_status(:ok)

      patch "#{path}/#{owner_membership.id}", params: { membership: { role: "assistant" } },
                                              headers: auth_header_for(assistant.user), as: :json
      expect(response).to have_http_status(:ok)
      expect(owner_membership.reload.role).to eq("assistant")

      patch "#{path}/#{assistant.id}", params: { membership: { role: "coach" } }, headers: auth_header_for(owner), as: :json
      expect(response).to have_http_status(:forbidden)
      expect(assistant.reload.role).to eq("owner")
    end

    it "returns 422 and changes nothing when the last owner is demoted to assistant" do
      patch "#{path}/#{owner_membership.id}", params: { membership: { role: "assistant" } },
                                              headers: auth_header_for(owner), as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(owner_membership.reload.role).to eq("owner")
    end

    it "lets an owner demote themself while another owner exists" do
      assistant.update!(role: "owner")

      patch "#{path}/#{owner_membership.id}", params: { membership: { role: "coach" } }, headers: auth_header_for(owner), as: :json

      expect(response).to have_http_status(:ok)
      expect(owner_membership.reload.role).to eq("coach")
    end
  end

  describe "DELETE" do
    it "removes a member" do
      delete "#{path}/#{assistant.id}", headers: auth_header_for(owner)

      expect(response).to have_http_status(:no_content)
      expect(Membership.exists?(assistant.id)).to be(false)
      expect(User.exists?(assistant.user_id)).to be(true)
    end

    it "returns 422 when removing the last owner" do
      delete "#{path}/#{owner_membership.id}", headers: auth_header_for(owner)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to eq("La organización debe tener al menos un propietario")
      expect(Membership.exists?(owner_membership.id)).to be(true)
    end

    it "lets an owner leave while another owner exists, and then they lose access (404)" do
      assistant.update!(role: "owner")

      delete "#{path}/#{owner_membership.id}", headers: auth_header_for(owner)

      expect(response).to have_http_status(:no_content)
      expect(organization.memberships.owners.pluck(:id)).to eq([ assistant.id ])

      get path, headers: auth_header_for(owner)
      expect(response).to have_http_status(:not_found)
    end

    it "returns 422 when removing the last owner even if other members remain" do
      create(:membership, organization: organization, role: "coach")

      expect { delete "#{path}/#{owner_membership.id}", headers: auth_header_for(owner) }
        .not_to change(Membership, :count)

      expect(response).to have_http_status(:unprocessable_content)
    end
  end
end
