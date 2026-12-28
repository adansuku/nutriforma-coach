# frozen_string_literal: true

require "rails_helper"

# Acceptance criterion of NUTRI-044: coach A invites → the client accepts
# (registering with the code, or as an existing user) → the client appears
# in coach A's list, and not in coach B's (same organization) nor in another
# organization's. The owner sees them too.
RSpec.describe "Coach ↔ client flow", type: :request do
  let(:organization) { create(:organization) }
  let(:owner) { create(:membership, :owner, organization: organization).user }
  let(:coach_a) { create(:membership, organization: organization, role: "coach").user }
  let(:coach_b) { create(:membership, organization: organization, role: "coach").user }
  let(:other_org) { create(:organization) }
  let(:other_owner) { create(:membership, :owner, organization: other_org).user }

  def invite(email: nil)
    post "/v1/organizations/#{organization.id}/clients", params: { email: email }.compact,
                                                         headers: auth_header_for(coach_a), as: :json
    expect(response).to have_http_status(:created)
    response.parsed_body["code"]
  end

  def client_ids(user, org = organization)
    get "/v1/organizations/#{org.id}/clients", headers: auth_header_for(user)
    expect(response).to have_http_status(:ok)
    response.parsed_body.filter_map { |link| link.dig("client", "id") }
  end

  def expect_only_coach_a_sees(client_id)
    expect(client_ids(coach_a)).to eq([ client_id ])
    expect(client_ids(owner)).to eq([ client_id ])
    expect(client_ids(coach_b)).to be_empty
    expect(client_ids(other_owner, other_org)).to be_empty
    get "/v1/organizations/#{organization.id}/clients", headers: auth_header_for(other_owner)
    expect(response).to have_http_status(:not_found)
  end

  it "a new client registers with the code" do
    code = invite(email: "luis@test.com")

    post "/v1/auth/register", params: { user: { email: "luis@test.com", password: "password123", name: "Luis", consent: true,
                                                invitation_code: code } }, as: :json
    expect(response).to have_http_status(:created)
    client_id = response.parsed_body.dig("user", "id")
    expect(response.parsed_body.dig("user", "coach", "coach_name")).to eq(coach_a.name)

    expect_only_coach_a_sees(client_id)
  end

  it "an existing user accepts a code-only invitation" do
    code = invite
    client = create(:user)

    get "/v1/client-invitations/#{code}"
    expect(response.parsed_body["status"]).to eq("invited")

    post "/v1/client-invitations/#{code}/accept", headers: auth_header_for(client), as: :json
    expect(response).to have_http_status(:created)

    expect_only_coach_a_sees(client.id)
    get "/v1/coach", headers: auth_header_for(client)
    expect(response.parsed_body.dig("coach", "coach_name")).to eq(coach_a.name)
  end

  it "an existing user accepts an email invitation from their pending list" do
    client = create(:user, email: "luis@test.com")
    bystander = create(:user)
    code = invite(email: "Luis@Test.com")

    get "/v1/coach", headers: auth_header_for(bystander)
    expect(response.parsed_body["pending_invitations"]).to be_empty

    get "/v1/coach", headers: auth_header_for(client)
    pending = response.parsed_body["pending_invitations"]
    expect(pending.pluck("code")).to eq([ code ])

    post "/v1/client-invitations/#{pending.first['code']}/accept", headers: auth_header_for(client), as: :json
    expect(response).to have_http_status(:created)

    get "/v1/coach", headers: auth_header_for(client)
    expect(response.parsed_body).to include("pending_invitations" => [])
    expect(response.parsed_body.dig("coach", "coach_name")).to eq(coach_a.name)
    expect_only_coach_a_sees(client.id)
  end

  it "a client who unlinked can be invited and accepted again" do
    client = create(:user, email: "luis@test.com")
    post "/v1/client-invitations/#{invite(email: client.email)}/accept", headers: auth_header_for(client), as: :json
    expect(response).to have_http_status(:created)

    delete "/v1/coach", headers: auth_header_for(client)
    expect(response).to have_http_status(:no_content)
    expect(client_ids(coach_a)).to be_empty
    get "/v1/organizations/#{organization.id}/clients", params: { status: "archived" }, headers: auth_header_for(coach_a)
    expect(response.parsed_body.filter_map { |link| link.dig("client", "id") }).to eq([ client.id ])

    post "/v1/client-invitations/#{invite(email: client.email)}/accept", headers: auth_header_for(client), as: :json
    expect(response).to have_http_status(:created)

    expect_only_coach_a_sees(client.id)
    expect(CoachClient.where(client_id: client.id).pluck(:status)).to contain_exactly("archived", "active")
  end
end
