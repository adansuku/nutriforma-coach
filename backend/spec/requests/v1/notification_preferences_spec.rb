# frozen_string_literal: true

require "rails_helper"

RSpec.describe "V1 notification preferences", type: :request do
  let(:user) { create(:user) }
  let(:headers) { auth_header_for(user) }

  def entry(body, kind)
    body["preferences"].find { |item| item["kind"] == kind }
  end

  describe "GET /v1/notification_preferences" do
    it "requires authentication" do
      get "/v1/notification_preferences"

      expect(response).to have_http_status(:unauthorized)
    end

    it "lists the athlete kinds with the defaults resolved" do
      get "/v1/notification_preferences", headers: headers

      body = response.parsed_body
      expect(response).to have_http_status(:ok)
      expect(body["preferences"].pluck("kind")).to match_array(NotificationCatalog::ATHLETE_KINDS)
      expect(entry(body, "plan_assigned")["channels"]).to eq("in_app" => true, "email" => true, "push" => false)
      expect(entry(body, "plan_generated")["channels"]).to eq("in_app" => true, "email" => false, "push" => false)
    end

    it "adds the coach kinds for a coach account" do
      coach = create(:user, :coach)

      get "/v1/notification_preferences", headers: auth_header_for(coach)

      kinds = response.parsed_body["preferences"].pluck("kind")
      expect(kinds).to include("checkin_received", "client_inactive", "daily_digest", "plan_assigned")
      expect(kinds.uniq.size).to eq(kinds.size)
    end

    it "adds the coach kinds for an organization member" do
      member = create(:membership, role: "assistant").user

      get "/v1/notification_preferences", headers: auth_header_for(member)

      expect(response.parsed_body["preferences"].pluck("kind")).to include("checkin_received")
    end

    it "shows the stored values" do
      create(:notification_preference, user: user, kind: "plan_assigned", channel: "email", enabled: false)

      get "/v1/notification_preferences", headers: headers

      expect(entry(response.parsed_body, "plan_assigned")["channels"]["email"]).to be(false)
    end

    it "never shows another user's preferences" do
      create(:notification_preference, kind: "plan_assigned", channel: "email", enabled: false)

      get "/v1/notification_preferences", headers: headers

      expect(entry(response.parsed_body, "plan_assigned")["channels"]["email"]).to be(true)
    end
  end

  describe "PUT /v1/notification_preferences" do
    def put_preferences(preferences, as: headers)
      put "/v1/notification_preferences", params: { preferences: preferences }, headers: as, as: :json
    end

    it "requires authentication" do
      put "/v1/notification_preferences", params: { preferences: [] }, as: :json

      expect(response).to have_http_status(:unauthorized)
    end

    it "upserts and returns the same shape as GET" do
      put_preferences([ { kind: "plan_assigned", channel: "email", enabled: false },
                        { kind: "plan_generated", channel: "push", enabled: true } ])

      body = response.parsed_body
      expect(response).to have_http_status(:ok)
      expect(entry(body, "plan_assigned")["channels"]).to eq("in_app" => true, "email" => false, "push" => false)
      expect(entry(body, "plan_generated")["channels"]["push"]).to be(true)

      put_preferences([ { kind: "plan_assigned", channel: "email", enabled: true } ])

      expect(user.notification_preferences.count).to eq(2)
      expect(entry(response.parsed_body, "plan_assigned")["channels"]["email"]).to be(true)
    end

    it "makes Notify obey the stored choice" do
      put_preferences([ { kind: "plan_generated", channel: "in_app", enabled: false } ])

      expect(Notify.call(user: user, kind: "plan_generated")).to be_nil
    end

    it "answers 422 for an unknown kind, writing nothing" do
      put_preferences([ { kind: "plan_assigned", channel: "email", enabled: false },
                        { kind: "bogus", channel: "email", enabled: true } ])

      expect(response).to have_http_status(:unprocessable_content)
      expect(user.notification_preferences).to be_empty
    end

    it "answers 422 for an unknown channel" do
      put_preferences([ { kind: "plan_assigned", channel: "sms", enabled: true } ])

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "answers 422 for a non-boolean enabled" do
      put_preferences([ { kind: "plan_assigned", channel: "email", enabled: "maybe" } ])

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "answers 422 for a malformed body" do
      put "/v1/notification_preferences", params: { preferences: "all" }, headers: headers, as: :json

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "only touches the signed-in user" do
      other = create(:user)

      put_preferences([ { kind: "plan_assigned", channel: "email", enabled: false } ])

      expect(other.notification_preferences).to be_empty
    end
  end
end
