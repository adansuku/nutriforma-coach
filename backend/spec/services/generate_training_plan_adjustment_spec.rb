# frozen_string_literal: true

require "rails_helper"

# NUTRI-021: the next week's training plan applies the check-in's volume
# delta via Rules::TrainingPlanBuilder, and regenerating a week is idempotent.
RSpec.describe GenerateTrainingPlan do
  before { seed_catalog! }

  it "reduces strength sets for a negative volume delta (deload)" do
    profile = create(:profile, level: "intermediate")
    baseline = described_class.new(profile.user, week: 1).call
    baseline_sets = baseline.sessions.flat_map(&:session_exercises).first.sets

    plan = described_class.new(profile.user, week: 2, delta_volume_pct: -0.5).call
    sets = plan.sessions.flat_map(&:session_exercises).first.sets

    expect(sets).to be < baseline_sets
  end

  it "is idempotent: regenerating the same week updates the existing plan instead of creating a second one" do
    profile = create(:profile)
    described_class.new(profile.user, week: 1).call

    expect do
      described_class.new(profile.user, week: 1, delta_volume_pct: -0.25).call
    end.not_to change(profile.user.training_plans, :count)
  end

  it "replaces the previous week's sessions when regenerated" do
    profile = create(:profile)
    plan = described_class.new(profile.user, week: 1).call
    original_session_ids = plan.sessions.ids

    described_class.new(profile.user, week: 1, delta_volume_pct: -0.5).call

    expect(Session.where(id: original_session_ids)).to be_empty
  end
end
