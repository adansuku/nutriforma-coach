# frozen_string_literal: true

require "rails_helper"

RSpec.describe "V1 injuries", type: :request do
  let(:user) { create(:user) }
  let(:headers) { auth_header_for(user) }

  before { create(:profile, user: user) }

  describe "GET /v1/profiles/injuries" do
    it "lists the user's injuries" do
      create(:injury, profile: user.profile, area: "knee")
      get "/v1/profiles/injuries", headers: headers

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.size).to eq(1)
      expect(response.parsed_body.first["area"]).to eq("knee")
    end
  end

  describe "POST /v1/profiles/injuries" do
    it "creates an injury on the user's profile" do
      post "/v1/profiles/injuries", params: { injury: { area: "shoulder", note: "twinge" } },
                                     headers: headers, as: :json

      expect(response).to have_http_status(:created)
      expect(user.profile.injuries.count).to eq(1)
    end

    it "enqueues a training plan regeneration when one already exists (NUTRI-021)" do
      create(:training_plan, user: user, week: 1)

      expect do
        post "/v1/profiles/injuries", params: { injury: { area: "shoulder" } }, headers: headers, as: :json
      end.to have_enqueued_job(RegenerateWeeklyPlansJob).with(user.id, reason: "injury_changed")
    end

    it "does not enqueue anything when there is no training plan yet" do
      expect do
        post "/v1/profiles/injuries", params: { injury: { area: "shoulder" } }, headers: headers, as: :json
      end.not_to have_enqueued_job(RegenerateWeeklyPlansJob)
    end
  end

  describe "DELETE /v1/profiles/injuries/:id" do
    it "deletes the user's own injury" do
      injury = create(:injury, profile: user.profile)
      delete "/v1/profiles/injuries/#{injury.id}", headers: headers

      expect(response).to have_http_status(:no_content)
      expect(Injury.exists?(injury.id)).to be(false)
    end

    it "enqueues a training plan regeneration when one already exists (NUTRI-021)" do
      injury = create(:injury, profile: user.profile)
      create(:training_plan, user: user, week: 1)

      expect do
        delete "/v1/profiles/injuries/#{injury.id}", headers: headers
      end.to have_enqueued_job(RegenerateWeeklyPlansJob).with(user.id, reason: "injury_changed")
    end

    it "does not allow deleting another user's injury" do
      user_a = user
      user_b = create(:user)
      profile_b = create(:profile, user: user_b)
      injury_b = create(:injury, profile: profile_b)

      delete "/v1/profiles/injuries/#{injury_b.id}", headers: auth_header_for(user_a)

      expect(response).to have_http_status(:not_found)
      expect(Injury.exists?(injury_b.id)).to be(true)
    end
  end

  describe "cross-user access to index/create" do
    it "only ever operates on the authenticated user's own profile" do
      user_a = user
      user_b = create(:user)
      profile_b = create(:profile, user: user_b)
      create(:injury, profile: profile_b, area: "ankle")

      get "/v1/profiles/injuries", headers: auth_header_for(user_a)

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to be_empty
    end
  end
end
