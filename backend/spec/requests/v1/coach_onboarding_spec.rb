# frozen_string_literal: true

require "rails_helper"

# NUTRI-043 acceptance criterion, end to end through the API: a coach
# registers, invites an assistant, the assistant joins with the token and
# shows up in the members list with their role.
RSpec.describe "Coach onboarding", type: :request do
  def register(attrs)
    post "/v1/auth/register", params: { user: { password: "password123", consent: true }.merge(attrs) }, as: :json
    expect(response).to have_http_status(:created)
    [ response.parsed_body["user"], { "Authorization" => response.headers["Authorization"] } ]
  end

  def login(email)
    post "/v1/auth/login", params: { user: { email: email, password: "password123" } }, as: :json
    { "Authorization" => response.headers["Authorization"] }
  end

  let!(:coach) { register(email: "laura@test.com", name: "Laura", role: "coach", organization_name: "Laura Training") }
  let(:coach_user) { coach.first }
  let(:coach_auth) { coach.last }
  let(:organization_id) { coach_user.dig("memberships", 0, "organization_id") }

  def invite_assistant(email)
    post "/v1/organizations/#{organization_id}/invitations",
         params: { invitation: { email: email, role: "assistant" } }, headers: coach_auth, as: :json
    expect(response).to have_http_status(:created)
    response.parsed_body["token"]
  end

  def members
    get "/v1/organizations/#{organization_id}/memberships", headers: coach_auth
    response.parsed_body.map { |m| [ m.dig("user", "email"), m["role"] ] }
  end

  it "registers the coach as owner of a one-person organization" do
    expect(coach_user).to include("role" => "coach")
    expect(coach_user["memberships"]).to match([ hash_including("organization_name" => "Laura Training", "role" => "owner") ])
  end

  it "lets a new assistant register with the invitation token" do
    token = invite_assistant("pablo@test.com")

    get "/v1/invitations/#{token}"
    expect(response.parsed_body).to include("organization_name" => "Laura Training", "role" => "assistant")

    assistant, = register(email: "pablo@test.com", name: "Pablo", invitation_token: token)

    expect(assistant["role"]).to eq("coach")
    expect(assistant["memberships"]).to match([ hash_including("organization_id" => organization_id, "role" => "assistant") ])
    expect(members).to eq([ [ "laura@test.com", "owner" ], [ "pablo@test.com", "assistant" ] ])
  end

  it "gives the joined assistant read access to the team but no management rights" do
    token = invite_assistant("pablo@test.com")
    _, assistant_auth = register(email: "pablo@test.com", name: "Pablo", invitation_token: token)

    get "/v1/organizations/#{organization_id}/memberships", headers: assistant_auth
    expect(response).to have_http_status(:ok)

    post "/v1/organizations/#{organization_id}/invitations",
         params: { invitation: { email: "x@test.com", role: "coach" } }, headers: assistant_auth, as: :json
    expect(response).to have_http_status(:forbidden)

    get "/v1/organizations/#{organization_id}/invitations", headers: assistant_auth
    expect(response).to have_http_status(:forbidden)
  end

  it "does not let the token be reused by someone else once accepted" do
    token = invite_assistant("pablo@test.com")
    register(email: "pablo@test.com", name: "Pablo", invitation_token: token)

    post "/v1/auth/register",
         params: { user: { email: "intruder@test.com", password: "password123", consent: true, invitation_token: token } }, as: :json

    expect(response).to have_http_status(:unprocessable_content)
    expect(User.exists?(email: "intruder@test.com")).to be(false)
    expect(members).to eq([ [ "laura@test.com", "owner" ], [ "pablo@test.com", "assistant" ] ])
  end

  it "lets an existing user log in and accept the invitation" do
    create(:user, email: "marta@test.com", password: "password123")
    token = invite_assistant("marta@test.com")

    post "/v1/invitations/#{token}/accept", headers: login("marta@test.com"), as: :json
    expect(response).to have_http_status(:created)

    expect(members).to eq([ [ "laura@test.com", "owner" ], [ "marta@test.com", "assistant" ] ])

    get "/v1/users/me", headers: login("marta@test.com")
    expect(response.parsed_body).to include("role" => "coach")
    expect(response.parsed_body["memberships"]).to match([ hash_including("organization_name" => "Laura Training", "role" => "assistant") ])
  end
end
