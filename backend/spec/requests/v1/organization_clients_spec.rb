# frozen_string_literal: true

require "rails_helper"

RSpec.describe "V1::OrganizationClients", type: :request do
  let(:organization) { create(:organization) }
  let(:owner) { create(:membership, :owner, organization: organization).user }
  let(:coach) { create(:membership, organization: organization, role: "coach").user }
  let(:assistant) { create(:membership, :assistant, organization: organization).user }
  let(:path) { "/v1/organizations/#{organization.id}/clients" }

  describe "POST /clients" do
    it "creates an email invitation with the contract shape" do
      post path, params: { email: "Luis@Test.com" }, headers: auth_header_for(coach), as: :json

      expect(response).to have_http_status(:created)
      body = response.parsed_body
      link = CoachClient.find(body["id"])
      expect(body.keys).to match_array(%w[id organization_id status coach client email code invite_url expires_at
                                          expired engine_plans assistant_ids accepted_at archived_at created_at])
      expect(body).to include(
        "organization_id" => organization.id, "status" => "invited", "email" => "luis@test.com",
        "coach" => { "id" => coach.id, "name" => coach.name, "email" => coach.email }, "client" => nil,
        "code" => link.code, "invite_url" => "nutriforma://join/#{link.code}", "expired" => false,
        "engine_plans" => false, "assistant_ids" => [], "accepted_at" => nil, "archived_at" => nil
      )
      expect(Time.iso8601(body["expires_at"])).to be_within(1.minute).of(7.days.from_now)
    end

    it "creates a code-only invitation with an empty body" do
      post path, headers: auth_header_for(coach), as: :json

      expect(response).to have_http_status(:created)
      expect(response.parsed_body).to include("email" => nil, "status" => "invited")
    end

    it "accepts a wrapped body too" do
      post path, params: { client: { email: "w@test.com" } }, headers: auth_header_for(coach), as: :json

      expect(response.parsed_body["email"]).to eq("w@test.com")
    end

    it "treats a non-object `client` body as empty (no 500)" do
      post path, params: { client: "oops" }, headers: auth_header_for(coach), as: :json

      expect(response).to have_http_status(:created)
      expect(response.parsed_body["email"]).to be_nil
    end

    it "lets the owner invite on behalf of a coach" do
      post path, params: { coach_id: coach.id }, headers: auth_header_for(owner), as: :json

      expect(response).to have_http_status(:created)
      expect(response.parsed_body["coach"]["id"]).to eq(coach.id)
      expect(CoachClient.find(response.parsed_body["id"]).invited_by).to eq(owner)
    end

    it "returns 422 when the owner names an assistant as the coach" do
      post path, params: { coach_id: assistant.id }, headers: auth_header_for(owner), as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to eq("El entrenador debe ser propietario o entrenador de la organización")
    end

    it "returns 422 for an invalid email, or the email of a member" do
      post path, params: { email: "nope" }, headers: auth_header_for(coach), as: :json
      expect(response).to have_http_status(:unprocessable_content)

      post path, params: { email: owner.email }, headers: auth_header_for(coach), as: :json
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to eq("Ese email pertenece a un miembro de la organización")
      expect(CoachClient.count).to eq(0)
    end
  end

  describe "GET /clients" do
    let!(:invited) { create(:coach_client, organization: organization, coach: coach, created_at: 2.days.ago) }
    let!(:active) { create(:coach_client, :active, organization: organization, coach: coach, created_at: 1.day.ago) }
    let!(:archived) { create(:coach_client, :archived, organization: organization, coach: coach) }

    it "lists invited and active clients by default, newest first" do
      get path, headers: auth_header_for(coach)

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.pluck("id")).to eq([ active.id, invited.id ])
    end

    it "filters by status" do
      get path, params: { status: "archived" }, headers: auth_header_for(coach)
      expect(response.parsed_body.pluck("id")).to eq([ archived.id ])

      get path, params: { status: "active,archived" }, headers: auth_header_for(coach)
      expect(response.parsed_body.pluck("id")).to contain_exactly(active.id, archived.id)
    end

    it "ignores unknown statuses" do
      get path, params: { status: "bogus" }, headers: auth_header_for(coach)

      expect(response.parsed_body.pluck("id")).to contain_exactly(active.id, invited.id)
    end

    it "hides the code once the invitation is no longer open" do
      get path, params: { status: "active,archived" }, headers: auth_header_for(coach)

      response.parsed_body.each do |link|
        expect(link).to include("code" => nil, "invite_url" => nil, "expires_at" => nil)
      end
      expect(response.parsed_body.find { |l| l["id"] == active.id }["client"]["id"]).to eq(active.client_id)
    end

    it "marks an expired invitation" do
      invited.update!(expires_at: 1.minute.ago)

      get path, headers: auth_header_for(coach)

      expect(response.parsed_body.find { |l| l["id"] == invited.id }["expired"]).to be(true)
    end
  end

  describe "PATCH /clients/:id" do
    let(:link) { create(:coach_client, :active, organization: organization, coach: coach) }

    it "toggles engine_plans" do
      patch "#{path}/#{link.id}", params: { engine_plans: true }, headers: auth_header_for(coach), as: :json

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["engine_plans"]).to be(true)
      expect(link.reload.engine_plans).to be(true)
    end

    it "accepts engine_plans as a string and keeps the value when it is null" do
      patch "#{path}/#{link.id}", params: { engine_plans: "true" }, headers: auth_header_for(coach), as: :json
      expect(link.reload.engine_plans).to be(true)

      patch "#{path}/#{link.id}", params: { engine_plans: nil }, headers: auth_header_for(coach), as: :json
      expect(response).to have_http_status(:ok)
      expect(link.reload.engine_plans).to be(true)
    end

    # A null coach_id keeps the current coach, so it is not a reassignment
    # and must not need reassign_clients (a form that sends every field).
    it "lets the coach send a null coach_id along with engine_plans" do
      patch "#{path}/#{link.id}", params: { engine_plans: true, coach_id: nil },
                                  headers: auth_header_for(coach), as: :json

      expect(response).to have_http_status(:ok)
      expect(link.reload).to have_attributes(coach_id: coach.id, engine_plans: true)
    end

    it "still forbids the coach a non-null coach_id, even their own" do
      patch "#{path}/#{link.id}", params: { coach_id: coach.id }, headers: auth_header_for(coach), as: :json

      expect(response).to have_http_status(:forbidden)
    end

    it "returns 422 when the owner reassigns to an assistant member" do
      patch "#{path}/#{link.id}", params: { coach_id: assistant.id }, headers: auth_header_for(owner), as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to eq("El entrenador debe ser propietario o entrenador de la organización")
      expect(link.reload.coach_id).to eq(coach.id)
    end

    it "moves the client from the old coach's reach to the new coach's on reassign" do
      other = create(:membership, organization: organization, role: "coach").user

      patch "#{path}/#{link.id}", params: { coach_id: other.id }, headers: auth_header_for(owner), as: :json
      expect(response).to have_http_status(:ok)

      get "#{path}/#{link.id}", headers: auth_header_for(coach)
      expect(response).to have_http_status(:not_found)
      get path, headers: auth_header_for(other)
      expect(response.parsed_body.pluck("id")).to eq([ link.id ])
      get "/v1/coach", headers: auth_header_for(link.client)
      expect(response.parsed_body.dig("coach", "coach_name")).to eq(other.name)
    end

    it "lets the owner reassign to another coach" do
      other = create(:membership, organization: organization, role: "coach").user

      patch "#{path}/#{link.id}", params: { coach_id: other.id }, headers: auth_header_for(owner), as: :json

      expect(response.parsed_body["coach"]["id"]).to eq(other.id)
    end

    it "returns 422 when reassigning to a non-member and changes nothing" do
      patch "#{path}/#{link.id}", params: { coach_id: create(:user).id, engine_plans: true },
                                  headers: auth_header_for(owner), as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(link.reload).to have_attributes(coach_id: coach.id, engine_plans: false)
    end

    it "returns 422 for an archived client" do
      link.update!(status: "archived", archived_at: Time.current)

      patch "#{path}/#{link.id}", params: { engine_plans: true }, headers: auth_header_for(coach), as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to eq("El cliente está archivado")
    end

    it "returns 404 for a client of another organization" do
      foreign = create(:coach_client, :active)

      patch "#{path}/#{foreign.id}", params: { engine_plans: true }, headers: auth_header_for(owner), as: :json

      expect(response).to have_http_status(:not_found)
      expect(foreign.reload.engine_plans).to be(false)
    end
  end

  describe "POST /clients/:id/archive" do
    it "archives an active client" do
      link = create(:coach_client, :active, organization: organization, coach: coach)

      post "#{path}/#{link.id}/archive", headers: auth_header_for(coach), as: :json

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to include("status" => "archived")
      expect(response.parsed_body["archived_at"]).to be_present
    end

    it "revokes an invitation: the code stops working" do
      link = create(:coach_client, organization: organization, coach: coach)

      post "#{path}/#{link.id}/archive", headers: auth_header_for(coach), as: :json
      post "/v1/client-invitations/#{link.code}/accept", headers: auth_header_for(create(:user)), as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to eq("Esta invitación ya no está disponible")
    end

    it "returns 422 when already archived" do
      link = create(:coach_client, :archived, organization: organization, coach: coach)

      post "#{path}/#{link.id}/archive", headers: auth_header_for(coach), as: :json

      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  describe "PUT|DELETE /clients/:id/assistants/:user_id" do
    let(:link) { create(:coach_client, :active, organization: organization, coach: coach) }

    it "assigns and unassigns an assistant, idempotently" do
      2.times { put "#{path}/#{link.id}/assistants/#{assistant.id}", headers: auth_header_for(coach), as: :json }
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["assistant_ids"]).to eq([ assistant.id ])

      2.times { delete "#{path}/#{link.id}/assistants/#{assistant.id}", headers: auth_header_for(coach), as: :json }
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["assistant_ids"]).to eq([])
    end

    it "lets the assigned assistant see the client" do
      put "#{path}/#{link.id}/assistants/#{assistant.id}", headers: auth_header_for(owner), as: :json

      get path, headers: auth_header_for(assistant)

      expect(response.parsed_body.pluck("id")).to eq([ link.id ])
    end

    it "returns 422 when the user is not an assistant of the organization" do
      put "#{path}/#{link.id}/assistants/#{coach.id}", headers: auth_header_for(owner), as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to eq("La persona debe ser asistente de la organización")
    end
  end
end
