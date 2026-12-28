# frozen_string_literal: true

require "rails_helper"

# NUTRI-060: the client side of the coach conversation.
RSpec.describe "V1::Conversations", type: :request do
  let(:link) { create(:coach_client, :active) }
  let(:client) { link.client }
  let(:coach) { link.coach }
  let(:conversation) { Conversation.for_link(link) }
  let(:headers) { auth_header_for(client) }
  let(:plan) { create(:training_plan, user: client, starts_on: Date.new(2026, 12, 14)) }
  let(:session) { create(:session, training_plan: plan, day: 3, name: "Leg day") }

  it "needs a token" do
    get "/v1/conversation"

    expect(response).to have_http_status(:unauthorized)
  end

  it "is 404 without an active coach link" do
    get "/v1/conversation", headers: auth_header_for(create(:user))

    expect(response).to have_http_status(:not_found)
    link.update!(status: "archived")
    get "/v1/conversation", headers: headers
    expect(response).to have_http_status(:not_found)
  end

  describe "GET /v1/conversation" do
    it "returns the conversation with the unread count" do
      say(conversation, coach, "one")
      say(conversation, coach, "two")

      get "/v1/conversation", headers: headers

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to include(
        "id" => conversation.id, "coach_client_id" => link.id, "status" => "active", "read_only" => false,
        "unread_count" => 2, "poll_interval_seconds" => 15,
        "coach" => { "id" => coach.id, "name" => coach.name.presence || coach.email },
        "client" => { "id" => client.id, "name" => client.name.presence || client.email }
      )
    end
  end

  describe "GET /v1/conversation/messages" do
    it "lists oldest first with the anchor summary and the viewer flags" do
      say(conversation, coach, "Look at this", session_id: session.id)
      say(conversation, client, "Thanks")

      get "/v1/conversation/messages", headers: headers

      messages = response.parsed_body["messages"]
      expect(messages.pluck("body")).to eq([ "Look at this", "Thanks" ])
      expect(messages.first).to include("from" => "coach", "mine" => false, "session_id" => session.id,
                                        "meal_id" => nil, "image_url" => nil,
                                        "anchor" => { "type" => "session", "id" => session.id, "date" => "2026-12-16",
                                                      "title" => "Leg day" })
      expect(messages.last).to include("from" => "client", "mine" => true, "anchor" => nil)
      expect(response.parsed_body).to include("unread_count" => 1, "read_only" => false, "poll_interval_seconds" => 15)
    end

    it "summarizes a meal anchor with its recipe" do
      meal = create(:meal, nutrition_plan: create(:nutrition_plan, user: client, starts_on: Date.new(2026, 12, 14)), day: 1)
      say(conversation, coach, "Meal", meal_id: meal.id)

      get "/v1/conversation/messages", headers: headers

      expect(response.parsed_body["messages"].first["anchor"])
        .to eq("type" => "meal", "id" => meal.id, "date" => "2026-12-14", "title" => meal.recipe.name)
    end

    it "loads the anchors' plans and recipes without one query per message" do
      nutrition_plan = create(:nutrition_plan, user: client, starts_on: Date.new(2026, 12, 14))
      3.times do |i|
        say(conversation, coach, "Session #{i}", session_id: create(:session, training_plan: plan, day: i + 1).id)
        say(conversation, coach, "Meal #{i}", meal_id: create(:meal, nutrition_plan: nutrition_plan, day: i + 1).id)
      end
      tables = []
      callback = lambda do |*, payload|
        tables << Regexp.last_match(1) if payload[:sql] =~ /\ASELECT .* FROM "(training_plans|nutrition_plans|recipes)"/
      end

      ActiveSupport::Notifications.subscribed(callback, "sql.active_record") do
        get "/v1/conversation/messages", headers: headers
      end

      expect(response.parsed_body["messages"].map { |m| m["anchor"]["date"] }).to all(be_present)
      expect(tables.tally).to eq("training_plans" => 1, "nutrition_plans" => 1, "recipes" => 1)
    end

    it "polls with the after cursor" do
      first = say(conversation, coach, "one")
      say(conversation, coach, "two")

      get "/v1/conversation/messages", params: { after: first.created_at.iso8601(6) }, headers: headers

      expect(response.parsed_body["messages"].pluck("body")).to eq([ "two" ])
    end

    it "limits to the latest ones" do
      3.times { |index| say(conversation, coach, "m#{index}") }

      get "/v1/conversation/messages", params: { limit: 2 }, headers: headers

      expect(response.parsed_body["messages"].pluck("body")).to eq(%w[m1 m2])
    end

    it "rejects a malformed cursor" do
      get "/v1/conversation/messages", params: { after: "yesterday" }, headers: headers

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "never shows another link's messages" do
      other = Conversation.for_link(create(:coach_client, :active))
      say(other, other.coach_client.coach, "secret")

      get "/v1/conversation/messages", headers: headers

      expect(response.parsed_body["messages"]).to be_empty
    end
  end

  describe "POST /v1/conversation/messages" do
    it "sends a message to the coach and notifies them" do
      post "/v1/conversation/messages", params: { body: "Hi coach", session_id: session.id }, headers: headers, as: :json

      expect(response).to have_http_status(:created)
      expect(response.parsed_body).to include("body" => "Hi coach", "from" => "client", "mine" => true)
      expect(response.parsed_body["anchor"]).to include("type" => "session", "id" => session.id)
      expect(coach.notices.where(kind: "message_new").count).to eq(1)
    end

    it "accepts a wrapped body and an https image" do
      post "/v1/conversation/messages", params: { message: { body: "Pic", image_url: "https://cdn.test/a.png" } },
                                        headers: headers, as: :json

      expect(response).to have_http_status(:created)
      expect(response.parsed_body["image_url"]).to eq("https://cdn.test/a.png")
    end

    it "returns 422 for invalid messages" do
      [ { body: "" }, { body: "x" * 2001 }, { body: "x", image_url: "http://a.com/b.png" },
        { body: "x", session_id: create(:session).id } ].each do |params|
        post "/v1/conversation/messages", params: params, headers: headers, as: :json

        expect(response).to have_http_status(:unprocessable_content), params.inspect
        expect(response.parsed_body["error"]).to be_present
      end
      expect(Message.count).to eq(0)
    end

    it "does not trust a sender in the body" do
      post "/v1/conversation/messages", params: { body: "x", sender_id: coach.id }, headers: headers, as: :json

      expect(Message.last.sender).to eq(client)
    end
  end

  describe "PUT /v1/conversation/read" do
    it "marks it read and clears the notice" do
      say(conversation, coach, "one")

      put "/v1/conversation/read", headers: headers

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to include("unread_count" => 0)
      expect(conversation.reload.unread_count(:client)).to eq(0)
      expect(client.notices.unread.where(kind: "message_new")).to be_empty
    end
  end
end
