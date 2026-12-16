# frozen_string_literal: true

require "rails_helper"

RSpec.describe "V1::Organizations", type: :request do
  let(:organization) { create(:organization, name: "Club Norte") }
  let!(:owner_membership) { create(:membership, :owner, organization: organization) }
  let(:owner) { owner_membership.user }

  describe "GET /v1/organizations" do
    it "lists only my organizations with my role in each" do
      create(:membership, :assistant, user: owner)
      create(:organization, name: "Not mine")

      get "/v1/organizations", headers: auth_header_for(owner)

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.map { |o| o.slice("name", "role") })
        .to contain_exactly({ "name" => "Club Norte", "role" => "owner" }, hash_including("role" => "assistant"))
      expect(response.parsed_body.first.keys).to contain_exactly("id", "name", "role", "created_at")
    end

    it "is empty for an athlete" do
      get "/v1/organizations", headers: auth_header_for(create(:user))

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to eq([])
    end
  end

  describe "GET /v1/organizations/:id" do
    it "returns the organization with my role" do
      get "/v1/organizations/#{organization.id}", headers: auth_header_for(owner)

      expect(response.parsed_body).to include("id" => organization.id, "name" => "Club Norte", "role" => "owner")
    end
  end

  describe "PATCH /v1/organizations/:id" do
    it "renames the organization" do
      patch "/v1/organizations/#{organization.id}", params: { organization: { name: "Club Sur" } },
                                                     headers: auth_header_for(owner), as: :json

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["name"]).to eq("Club Sur")
      expect(organization.reload.name).to eq("Club Sur")
    end

    it "accepts a flat body" do
      patch "/v1/organizations/#{organization.id}", params: { name: "Club Flat" },
                                                     headers: auth_header_for(owner), as: :json

      expect(response).to have_http_status(:ok)
      expect(organization.reload.name).to eq("Club Flat")
    end

    it "returns 422 with an i18n message for a blank name" do
      patch "/v1/organizations/#{organization.id}", params: { organization: { name: "" } },
                                                     headers: auth_header_for(owner), as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to include("El nombre de la organización")
    end
  end
end
