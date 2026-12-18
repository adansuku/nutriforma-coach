# frozen_string_literal: true

require "rails_helper"

RSpec.describe "V1 goals", type: :request do
  let(:user) { create(:user) }
  let(:headers) { auth_header_for(user) }

  before { create(:profile, user: user) }

  describe "GET /v1/profiles/goals" do
    it "lists the user's goals" do
      create(:goal, profile: user.profile, event_type: "10k")
      get "/v1/profiles/goals", headers: headers

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.size).to eq(1)
      expect(response.parsed_body.first["event_type"]).to eq("10k")
    end
  end

  describe "current_phase" do
    let(:goal) { create(:goal, profile: user.profile, target_date: 10.weeks.from_now.to_date) }

    def current_phase_for(goal_id)
      get "/v1/profiles/goals", headers: headers
      response.parsed_body.find { |g| g["id"] == goal_id }["current_phase"]
    end

    it "returns the phase containing today" do
      create(:phase, goal: goal, phase_type: "base", starts_on: 2.weeks.ago.to_date, ends_on: 1.day.ago.to_date)
      create(:phase, goal: goal, phase_type: "build", starts_on: Date.current, ends_on: 3.weeks.from_now.to_date)

      expect(current_phase_for(goal.id)).to eq(
        "phase_type" => "build", "starts_on" => Date.current.to_s, "ends_on" => 3.weeks.from_now.to_date.to_s
      )
    end

    it "is null before the first phase" do
      create(:phase, goal: goal, starts_on: 1.week.from_now.to_date, ends_on: 3.weeks.from_now.to_date)

      expect(current_phase_for(goal.id)).to be_nil
    end

    it "is null after the last phase" do
      create(:phase, goal: goal, starts_on: 4.weeks.ago.to_date, ends_on: 1.day.ago.to_date)

      expect(current_phase_for(goal.id)).to be_nil
    end

    it "is null when the goal has no phases" do
      expect(current_phase_for(goal.id)).to be_nil
    end

    it "does not issue a phases query per goal in the index" do
      3.times do
        g = create(:goal, profile: user.profile)
        create(:phase, goal: g)
      end
      queries = []
      cb = ->(*, payload) { queries << payload[:sql] if payload[:sql].match?(/FROM "phases"/) }
      ActiveSupport::Notifications.subscribed(cb, "sql.active_record") do
        get "/v1/profiles/goals", headers: headers
      end

      expect(queries.size).to eq(1)
    end
  end

  describe "POST /v1/profiles/goals" do
    it "creates a date-bound goal on the user's profile" do
      target_date = (Date.current + 12.weeks).to_s
      post "/v1/profiles/goals",
           params: { goal: { event_type: "10k", target_date: target_date, target_metric: "sub-50min" } },
           headers: headers, as: :json

      expect(response).to have_http_status(:created)
      expect(user.profile.goals.count).to eq(1)
      expect(response.parsed_body["target_date"]).to eq(target_date)
    end

    it "includes a viability block and creates the goal's phases" do
      target_date = (Date.current + 12.weeks).to_s
      post "/v1/profiles/goals",
           params: { goal: { event_type: "10k", target_date: target_date } },
           headers: headers, as: :json

      expect(response.parsed_body["viability"]).to include("status" => "ok")
      goal = user.profile.goals.last
      expect(goal.phases.pluck(:phase_type)).to match_array(%w[base build peak taper])
    end

    it "returns the current phase from the day the goal is created, also after moving the date" do
      post "/v1/profiles/goals",
           params: { goal: { event_type: "10k", target_date: (Date.current + 12.weeks).to_s } },
           headers: headers, as: :json
      expect(response.parsed_body["current_phase"]).to include("phase_type" => "base")

      patch "/v1/profiles/goals/#{response.parsed_body['id']}",
            params: { goal: { target_date: (Date.current + 1.week).to_s } }, headers: headers, as: :json
      expect(response.parsed_body["current_phase"]).to include("phase_type" => "taper")
    end

    it "warns via viability when the deadline is too short, without blocking creation" do
      target_date = (Date.current + 3.weeks).to_s
      post "/v1/profiles/goals",
           params: { goal: { event_type: "marathon", target_date: target_date } },
           headers: headers, as: :json

      expect(response).to have_http_status(:created)
      expect(response.parsed_body["viability"]["status"]).to eq("warning")
      expect(response.parsed_body["viability"]["message"]).to be_present
    end

    it "returns 422 when target_date is missing" do
      post "/v1/profiles/goals", params: { goal: { event_type: "10k" } }, headers: headers, as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(user.profile.goals.count).to eq(0)
    end
  end

  describe "PATCH /v1/profiles/goals/:id" do
    it "updates the user's own goal" do
      goal = create(:goal, profile: user.profile, target_date: Date.current + 12.weeks)
      new_target_date = (Date.current + 16.weeks).to_s
      patch "/v1/profiles/goals/#{goal.id}", params: { goal: { target_date: new_target_date } },
                                              headers: headers, as: :json

      expect(response).to have_http_status(:ok)
      expect(goal.reload.target_date.to_s).to eq(new_target_date)
    end

    it "recomputes phases when target_date changes" do
      goal = create(:goal, profile: user.profile, target_date: Date.current + 12.weeks)
      AssignPhases.new(goal).call
      new_target_date = Date.current + 16.weeks
      patch "/v1/profiles/goals/#{goal.id}", params: { goal: { target_date: new_target_date.to_s } },
                                              headers: headers, as: :json

      expect(goal.reload.phases.order(:ends_on).last.ends_on).to eq(new_target_date)
    end
  end

  describe "DELETE /v1/profiles/goals/:id" do
    it "deletes the user's own goal" do
      goal = create(:goal, profile: user.profile)
      delete "/v1/profiles/goals/#{goal.id}", headers: headers

      expect(response).to have_http_status(:no_content)
      expect(Goal.exists?(goal.id)).to be(false)
    end

    it "does not allow deleting another user's goal" do
      user_a = user
      user_b = create(:user)
      profile_b = create(:profile, user: user_b)
      goal_b = create(:goal, profile: profile_b)

      delete "/v1/profiles/goals/#{goal_b.id}", headers: auth_header_for(user_a)

      expect(response).to have_http_status(:not_found)
      expect(Goal.exists?(goal_b.id)).to be(true)
    end
  end

  describe "regression: profiles without a goal" do
    it "keeps serving the training plan unaffected when the profile has no goal" do
      plan = create(:training_plan, user: user)

      get "/v1/profiles/goals", headers: headers
      expect(response.parsed_body).to be_empty

      get "/v1/training-plans/#{plan.id}", headers: headers
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["id"]).to eq(plan.id)
    end
  end
end
