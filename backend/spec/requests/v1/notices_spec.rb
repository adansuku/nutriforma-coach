# frozen_string_literal: true

require "rails_helper"

RSpec.describe "V1 notices", type: :request do
  let(:user) { create(:user) }
  let(:headers) { auth_header_for(user) }

  describe "GET /v1/notices" do
    it "requires authentication" do
      get "/v1/notices"
      expect(response).to have_http_status(:unauthorized)
    end

    it "lists own notices, latest first, with the unread count" do
      old = create(:notice, user: user, created_at: 2.days.ago)
      fresh = create(:notice, user: user, kind: "checkin_processed", payload: { rule: "R2" })
      create(:notice, user: user, read_at: Time.current, created_at: 3.days.ago)
      create(:notice)

      get "/v1/notices", headers: headers

      body = response.parsed_body
      expect(response).to have_http_status(:ok)
      expect(body["unread_count"]).to eq(2)
      expect(body["notices"].pluck("id").first(2)).to eq([ fresh.id, old.id ])
      expect(body["notices"].size).to eq(3)
      expect(body["notices"].first.keys).to contain_exactly("id", "kind", "payload", "read_at", "created_at")
    end

    it "leaves out the notices of the user as a coach (NUTRI-059)" do
      athlete = create(:notice, user: user, kind: "plan_assigned")
      create(:notice, user: user, kind: "checkin_received")

      get "/v1/notices", headers: headers

      expect(response.parsed_body["notices"].pluck("id")).to eq([ athlete.id ])
      expect(response.parsed_body["unread_count"]).to eq(1)
    end

    it "caps the list at 50" do
      create_list(:notice, 52, user: user)

      get "/v1/notices", headers: headers

      expect(response.parsed_body["notices"].size).to eq(50)
      expect(response.parsed_body["unread_count"]).to eq(52)
    end

    it "lazily creates the pending check-in notice once" do
      profile = create(:profile, user: user)
      profile.update_columns(created_at: 9.days.ago)

      2.times { get "/v1/notices", headers: headers }

      expect(response.parsed_body["notices"].map { |n| n["kind"] }).to eq([ "checkin_pending" ])
      expect(response.parsed_body["notices"].first["payload"]).to eq("week" => 1)
    end
  end

  describe "PUT /v1/notices/:id/read" do
    it "marks the notice as read" do
      notice = create(:notice, user: user)

      put "/v1/notices/#{notice.id}/read", headers: headers

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["read_at"]).to be_present
      expect(notice.reload).to be_read
    end

    it "answers 404 for another user's notice and leaves it unread" do
      other = create(:notice)

      put "/v1/notices/#{other.id}/read", headers: headers

      expect(response).to have_http_status(:not_found)
      expect(other.reload).not_to be_read
    end

    it "answers 404 for an unknown id" do
      put "/v1/notices/#{SecureRandom.uuid}/read", headers: headers
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "PUT /v1/notices/read_all" do
    it "marks only own notices as read" do
      create_list(:notice, 2, user: user)
      other = create(:notice)

      put "/v1/notices/read_all", headers: headers

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["unread_count"]).to eq(0)
      expect(user.notices.unread).to be_empty
      expect(other.reload).not_to be_read
    end
  end
end
