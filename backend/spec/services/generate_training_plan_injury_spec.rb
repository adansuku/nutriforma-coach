# frozen_string_literal: true

require "rails_helper"

# End-to-end check against the real catalog:seed data (NUTRI-007 pattern) and a
# real Injury (NUTRI-002/R11) — verifies the generator actually excludes
# exercises for the injured zone, not just that the builder's logic is sound
# in isolation.
RSpec.describe GenerateTrainingPlan do
  before { seed_catalog! }

  it "excludes exercises for the injured zone from the generated plan" do
    profile = create(:profile, equipment: "gym")
    create(:injury, profile: profile, area: "rodilla") # maps to "legs"

    plan = described_class.new(profile.user).call

    exercise_ids = plan.sessions.flat_map(&:session_exercises).map(&:exercise_id)
    leg_exercise_ids = Exercise.where(muscle_group: "legs").pluck(:id)
    expect(exercise_ids & leg_exercise_ids).to be_empty
  end

  it "still generates a plan with exercises from unaffected muscle groups" do
    profile = create(:profile, equipment: "gym")
    create(:injury, profile: profile, area: "rodilla")

    plan = described_class.new(profile.user).call

    strength_sessions = plan.sessions.where(type: "strength")
    expect(strength_sessions.flat_map(&:session_exercises)).not_to be_empty
  end

  it "does not exclude anything when there is no injury" do
    profile = create(:profile, equipment: "gym")

    plan = described_class.new(profile.user).call

    exercise_ids = plan.sessions.flat_map(&:session_exercises).map(&:exercise_id)
    leg_exercise_ids = Exercise.where(muscle_group: "legs").pluck(:id)
    expect(exercise_ids & leg_exercise_ids).not_to be_empty
  end
end
