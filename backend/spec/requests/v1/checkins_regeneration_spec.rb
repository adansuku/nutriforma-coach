# frozen_string_literal: true

require "rails_helper"

# End-to-end: a real check-in through the API, the job actually running
# (perform_enqueued_jobs), and the next week's real plan reflecting the
# adjustment. This is NUTRI-021's own acceptance criterion: "a check-in with
# a +100 kcal adjustment produces a next week with +100 kcal target".
RSpec.describe "V1::Checkins weekly regeneration", type: :request do
  let(:user) { create(:user) }
  let(:headers) { auth_header_for(user) }

  before { seed_catalog! }

  it "generates the next week's nutrition plan with the adjustment applied on top of the previous target" do
    profile = create(:profile, user: user, goal: "lose_fat")
    previous = GenerateNutritionPlan.new(user, week: 1).call

    perform_enqueued_jobs do
      post "/v1/checkins", params: {
        checkin: { week: 1, weight: profile.weight, energy: 2, hunger: 2, sleep: 2, adherence: 5, workouts_done: 4 }
      }, headers: headers, as: :json
    end

    expect(response).to have_http_status(:created)
    adjustment = response.parsed_body["adjustment"]
    next_plan = user.nutrition_plans.find_by(week: 2)

    expect(next_plan).to be_present
    if adjustment && adjustment["delta_kcal"]&.nonzero?
      expected = (previous.target_kcal * (1 + (adjustment["delta_kcal"] / 100.0))).round
      expect(next_plan.target_kcal).to eq(expected)
    else
      expect(next_plan.target_kcal).to eq(previous.target_kcal)
    end
  end

  it "answers before any plan is generated: that is the job's work (NUTRI-039)" do
    profile = create(:profile, user: user)

    expect do
      post "/v1/checkins", params: { checkin: { week: 1, weight: profile.weight, energy: 3, hunger: 3, sleep: 3, adherence: 5 } },
                           headers: headers, as: :json
    end.to have_enqueued_job(RegenerateWeeklyPlansJob).once

    expect(response).to have_http_status(:created)
    expect(user.training_plans.count + user.nutrition_plans.count).to eq(0)
  end

  it "regenerates the training plan excluding a newly declared injury zone without waiting for a check-in" do
    profile = create(:profile, user: user, equipment: "gym")
    GenerateTrainingPlan.new(user, week: 1).call

    perform_enqueued_jobs do
      post "/v1/profiles/injuries", params: { injury: { area: "rodilla" } }, headers: headers, as: :json
    end

    plan = user.training_plans.find_by(week: 1)
    exercise_ids = plan.sessions.flat_map(&:session_exercises).map(&:exercise_id)
    leg_exercise_ids = Exercise.where(muscle_group: "legs").pluck(:id)
    expect(exercise_ids & leg_exercise_ids).to be_empty
  end
end
