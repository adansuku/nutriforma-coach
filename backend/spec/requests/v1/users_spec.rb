# frozen_string_literal: true

require "rails_helper"

RSpec.describe "V1::Users", type: :request do
  describe "GET /v1/users/me" do
    let(:user) { create(:user) }

    it "returns the authenticated user" do
      get "/v1/users/me", headers: auth_header_for(user)

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["id"]).to eq(user.id)
      expect(response.parsed_body["email"]).to eq(user.email)
    end

    it "returns 401 without a token" do
      get "/v1/users/me"

      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "consent and disclaimer fields" do
    it "exposes them as null for an account without them" do
      get "/v1/users/me", headers: auth_header_for(create(:user))

      expect(response.parsed_body).to include("consented_at" => nil, "disclaimer_version" => nil,
                                              "disclaimer_accepted_at" => nil)
    end
  end

  describe "PUT /v1/users/me/disclaimer" do
    let(:user) { create(:user) }
    let(:accepted_at) { "2026-12-18T10:00:00Z" }

    it "stores the acceptance and returns the user" do
      put "/v1/users/me/disclaimer", params: { version: 2, accepted_at: accepted_at },
                                     headers: auth_header_for(user), as: :json

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to include("disclaimer_version" => 2)
      expect(Time.zone.parse(response.parsed_body["disclaimer_accepted_at"])).to eq(Time.zone.parse(accepted_at))
      expect(user.reload.disclaimer_version).to eq(2)
    end

    it "returns 422 with an i18n error for a bad version or date" do
      [ { version: 0, accepted_at: accepted_at }, { version: "x", accepted_at: accepted_at },
        { version: 99_999_999_999, accepted_at: accepted_at },
        { version: 1, accepted_at: "yesterday" }, { version: 1 } ].each do |params|
        put "/v1/users/me/disclaimer", params: params, headers: auth_header_for(user), as: :json

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body["error"]).to eq(I18n.t("users.errors.invalid_disclaimer"))
      end
      expect(user.reload.disclaimer_version).to be_nil
    end

    it "returns 401 without a token" do
      put "/v1/users/me/disclaimer", params: { version: 1, accepted_at: accepted_at }, as: :json

      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "GET /v1/users/me/export" do
    let(:user) { create(:user, consented_at: Time.current) }

    it "returns the user's data and never secrets or other people's data" do
      profile = create(:profile, user: user)
      create(:injury, profile: profile)
      plan = create(:training_plan, user: user)
      create(:session_exercise, session: create(:session, training_plan: plan))
      create(:meal, nutrition_plan: create(:nutrition_plan, user: user))
      create(:checkin, user: user)
      create(:measurement, user: user)
      create(:completion, user: user)
      create(:measurement) # someone else's

      get "/v1/users/me/export", headers: auth_header_for(user)

      expect(response).to have_http_status(:ok)
      body = response.parsed_body
      expect(body.keys).to include("exported_at", "user", "profile", "training_plans", "nutrition_plans", "checkins",
                                   "measurements", "substitutions", "completions", "session_feedbacks",
                                   "memberships", "coach_links")
      expect(body["user"]).to include("id" => user.id, "email" => user.email)
      expect(body["profile"]["injuries"].size).to eq(1)
      expect(body["training_plans"].first["sessions"].first["session_exercises"].size).to eq(1)
      expect(body["nutrition_plans"].first["meals"].size).to eq(1)
      expect([ body["checkins"], body["measurements"], body["completions"] ].map(&:size)).to eq([ 1, 1, 1 ])
      expect(response.body).not_to include("encrypted_password", "jti", user.jti)
    end

    it "includes messages, notices, preferences, favorites and only decided coach reviews" do
      link = create(:coach_client, :active, client: user)
      conversation = create(:conversation, coach_client: link)
      create(:message, conversation: conversation, sender: user, body: "Mine")
      create(:message, conversation: conversation, body: "From my coach")
      create(:message, body: "Somebody else's")
      create(:notice, user: user)
      create(:notification_preference, user: user)
      create(:library_favorite, user: user)
      pending, decided = [ 1, 2 ].map { |week| create(:checkin, user: user, week: week) }
      create(:checkin_review, checkin: pending, coach_client: link, notes: "engine proposal")
      create(:checkin_review, checkin: decided, coach_client: link, status: "discarded", comment: "Keep going")

      get "/v1/users/me/export", headers: auth_header_for(user)

      body = response.parsed_body
      expect(body["messages"].map { |m| [ m["body"], m["sent_by_me"] ] })
        .to contain_exactly([ "Mine", true ], [ "From my coach", false ])
      expect([ body["notices"], body["notification_preferences"], body["library_favorites"] ].map(&:size)).to eq([ 1, 1, 1 ])
      expect(body["checkins"].map { |c| c["review"]&.fetch("comment") }).to eq([ nil, "Keep going" ])
      expect(response.body).not_to include(link.code, "engine proposal")
    end

    it "returns a null profile for a user without one" do
      get "/v1/users/me/export", headers: auth_header_for(user)

      expect(response.parsed_body["profile"]).to be_nil
    end

    it "returns 401 without a token" do
      get "/v1/users/me/export"

      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "DELETE /v1/users/me" do
    let!(:user) { create(:user) }

    it "deletes the account with the right password" do
      create(:profile, user: user)

      expect { delete "/v1/users/me", params: { password: "password123" }, headers: auth_header_for(user), as: :json }
        .to change(User, :count).by(-1)

      expect(response).to have_http_status(:no_content)
      expect(Profile.where(user_id: user.id)).to be_empty
    end

    it "returns 422 and keeps the account with a wrong or missing password" do
      [ { password: "wrong" }, {} ].each do |params|
        expect { delete "/v1/users/me", params: params, headers: auth_header_for(user), as: :json }
          .not_to change(User, :count)

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body["error"]).to eq(I18n.t("users.errors.wrong_password"))
      end
    end

    it "returns 422 while the user is the last owner of an organization" do
      membership = create(:membership, :owner, user: user)

      expect { delete "/v1/users/me", params: { password: "password123" }, headers: auth_header_for(user), as: :json }
        .not_to change(User, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to eq(I18n.t("users.errors.last_owner"))
      expect(Membership.exists?(membership.id)).to be(true)
    end

    it "returns 401 without a token and never touches another account" do
      other = create(:user)

      delete "/v1/users/me", params: { password: "password123" }, as: :json

      expect(response).to have_http_status(:unauthorized)
      expect(User.exists?(other.id)).to be(true)
    end
  end
end
