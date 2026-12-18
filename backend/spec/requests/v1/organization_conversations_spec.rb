# frozen_string_literal: true

require "rails_helper"

# NUTRI-060: the coach side of the conversation and its permission matrix.
RSpec.describe "V1 organization conversations", type: :request do
  let(:organization) { create(:organization) }
  let(:owner) { create(:membership, :owner, organization: organization).user }
  let(:coach) { create(:membership, organization: organization).user }
  let(:other_coach) { create(:membership, organization: organization).user }
  let(:assistant) { create(:membership, :assistant, organization: organization).user }
  let(:outsider) { create(:membership, :owner).user }
  let(:link) { create(:coach_client, :active, organization: organization, coach: coach) }
  let(:client) { link.client }
  let(:conversation) { Conversation.for_link(link) }
  let(:base) { "/v1/organizations/#{organization.id}/clients/#{link.id}/conversation" }
  let(:session) { create(:session, training_plan: create(:training_plan, user: client), day: 2) }

  before { create(:coach_client_assistant, coach_client: link, assistant: assistant) }

  describe "permission matrix" do
    # [reads, writes] per user; out of reach is 404, no permission is 403
    {
      owner: [ :ok, :created ], coach: [ :ok, :created ], assistant: [ :ok, :forbidden ],
      other_coach: [ :not_found, :not_found ], outsider: [ :not_found, :not_found ]
    }.each do |role, (reads, writes)|
      it "#{role}: read #{reads}, write #{writes}, mark read #{writes == :created ? :ok : writes}" do
        user = send(role)
        say(conversation, client, "hi")

        get "#{base}/messages", headers: auth_header_for(user)
        expect(response).to have_http_status(reads)

        post "#{base}/messages", params: { body: "answer" }, headers: auth_header_for(user), as: :json
        expect(response).to have_http_status(writes)

        put "#{base}/read", headers: auth_header_for(user)
        expect(response).to have_http_status(writes == :created ? :ok : writes)
      end
    end

    it "keeps the client out of the organization endpoints" do
      get "#{base}/messages", headers: auth_header_for(client)

      expect(response).to have_http_status(:not_found)
    end

    it "is 401 without a token" do
      get base

      expect(response).to have_http_status(:unauthorized)
    end

    it "is 404 for a link of another organization or an invitation without client" do
      invited = create(:coach_client, organization: organization, coach: coach)

      get "/v1/organizations/#{create(:organization).id}/clients/#{link.id}/conversation", headers: auth_header_for(owner)
      expect(response).to have_http_status(:not_found)
      get "/v1/organizations/#{organization.id}/clients/#{invited.id}/conversation", headers: auth_header_for(owner)
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET conversation" do
    it "returns the coach-side unread count" do
      say(conversation, client, "one")

      get base, headers: auth_header_for(coach)

      expect(response.parsed_body).to include("id" => conversation.id, "unread_count" => 1, "read_only" => false)
    end
  end

  describe "POST messages" do
    it "sends the comment anchored to a session and tells the client" do
      post "#{base}/messages", params: { body: "Watch your knees", session_id: session.id },
                               headers: auth_header_for(coach), as: :json

      expect(response).to have_http_status(:created)
      expect(response.parsed_body).to include("from" => "coach", "mine" => true)
      expect(response.parsed_body["anchor"]).to include("type" => "session", "id" => session.id, "title" => "Sesión")
      expect(client.notices.where(kind: "message_new").count).to eq(1)
    end

    it "acceptance: a coach comment on a session shows in the client's messages linked to it" do
      post "#{base}/messages", params: { body: "Watch your knees", session_id: session.id },
                               headers: auth_header_for(coach), as: :json
      expect(response).to have_http_status(:created)

      get "/v1/conversation/messages", headers: auth_header_for(client)

      message = response.parsed_body["messages"].last
      expect(message).to include("body" => "Watch your knees", "from" => "coach", "session_id" => session.id)
      expect(message["anchor"]).to include("type" => "session", "id" => session.id)
      expect(response.parsed_body["unread_count"]).to eq(1)
    end

    it "rejects a session of another client with 422" do
      post "#{base}/messages", params: { body: "x", session_id: create(:session).id },
                               headers: auth_header_for(coach), as: :json

      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  describe "archived link" do
    before do
      say(conversation, client, "bye")
      link.update!(status: "archived")
    end

    it "keeps the history readable and flags it read-only" do
      get "#{base}/messages", headers: auth_header_for(owner)

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to include("read_only" => true)
      expect(response.parsed_body["messages"].size).to eq(1)
    end

    it "refuses new messages and reads" do
      post "#{base}/messages", params: { body: "x" }, headers: auth_header_for(owner), as: :json
      expect(response).to have_http_status(:forbidden)
      put "#{base}/read", headers: auth_header_for(owner)
      expect(response).to have_http_status(:forbidden)
    end
  end

  describe "GET /v1/organizations/:id/conversations (inbox)" do
    let(:inbox) { "/v1/organizations/#{organization.id}/conversations" }
    let(:other_link) { create(:coach_client, :active, organization: organization, coach: other_coach) }

    before do
      say(conversation, client, "first")
      say(conversation, client, "second")
      say(Conversation.for_link(other_link), other_link.client, "other coach client")
      Conversation.for_link(create(:coach_client, :active, organization: organization, coach: coach))
    end

    it "lists the coach's conversations with messages, with unread counts and last message" do
      get inbox, headers: auth_header_for(coach)

      expect(response).to have_http_status(:ok)
      body = response.parsed_body
      expect(body["unread_count"]).to eq(2)
      expect(body["conversations"].size).to eq(1)
      expect(body["conversations"].first).to include("coach_client_id" => link.id, "unread_count" => 2)
      expect(body["conversations"].first["last_message"]).to include("body" => "second", "from" => "client")
    end

    it "lists everything for the owner, newest first, and the assigned ones for an assistant" do
      get inbox, headers: auth_header_for(owner)
      expect(response.parsed_body["conversations"].pluck("coach_client_id")).to eq([ other_link.id, link.id ])

      get inbox, headers: auth_header_for(assistant)
      expect(response.parsed_body["conversations"].pluck("coach_client_id")).to eq([ link.id ])
    end

    it "drops the unread count once read" do
      put "#{base}/read", headers: auth_header_for(coach)

      get inbox, headers: auth_header_for(coach)

      expect(response.parsed_body["unread_count"]).to eq(0)
    end

    it "is 404 for an outsider and for a non-member client" do
      get inbox, headers: auth_header_for(outsider)
      expect(response).to have_http_status(:not_found)
      get inbox, headers: auth_header_for(client)
      expect(response).to have_http_status(:not_found)
    end
  end
end
