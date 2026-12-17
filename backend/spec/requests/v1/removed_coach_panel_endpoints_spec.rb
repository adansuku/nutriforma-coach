# frozen_string_literal: true

require "rails_helper"

# NUTRI-074: the coach's home and the client's file were only consumed by the
# Expo coach panel, which is gone (the coach works in /admin/panel). Their
# API endpoints no longer exist, even for an authorized member.
RSpec.describe "V1 removed coach panel endpoints", type: :request do
  let(:organization) { create(:organization) }
  let(:owner) { create(:membership, :owner, organization: organization).user }
  let(:link) { create(:coach_client, :active, organization: organization, coach: owner) }

  it "is 404 for the former dashboard and client overview" do
    [ "/v1/organizations/#{organization.id}/dashboard",
      "/v1/organizations/#{organization.id}/clients/#{link.id}/overview" ].each do |path|
      get path, headers: auth_header_for(owner)
      expect(response).to have_http_status(:not_found), "expected #{path} to be 404"
    end
  end
end
