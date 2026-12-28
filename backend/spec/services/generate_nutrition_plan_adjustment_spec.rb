# frozen_string_literal: true

require "rails_helper"

# NUTRI-021: the next week's calorie target applies the check-in's delta
# incrementally on top of the prior plan's target_kcal, not a fresh
# from-scratch TDEE calculation.
RSpec.describe GenerateNutritionPlan do
  before { seed_catalog! }

  it "keeps the from-scratch calculation for a user's first plan (no prior plan)" do
    profile = create(:profile)
    plan = described_class.new(profile.user, week: 1, delta_kcal_pct: -0.5).call

    from_scratch = Rules::CalorieCalculator.new(BuildAthlete.new(profile).call).target
    expect(plan.target_kcal).to eq(from_scratch)
  end

  it "applies a positive delta on top of the previous week's target" do
    profile = create(:profile)
    previous = described_class.new(profile.user, week: 1).call

    plan = described_class.new(profile.user, week: 2, delta_kcal_pct: 0.1).call

    expect(plan.target_kcal).to eq((previous.target_kcal * 1.1).round)
  end

  it "applies a negative delta on top of the previous week's target" do
    profile = create(:profile)
    previous = described_class.new(profile.user, week: 1).call

    plan = described_class.new(profile.user, week: 2, delta_kcal_pct: -0.1).call

    expect(plan.target_kcal).to eq((previous.target_kcal * 0.9).round)
  end

  it "never drops the target below the calorie floor even with a large negative delta" do
    profile = create(:profile, body_fat_pct: 15)
    previous = described_class.new(profile.user, week: 1).call

    plan = described_class.new(profile.user, week: 2, delta_kcal_pct: -0.9).call

    floor = Rules::CalorieCalculator.new(BuildAthlete.new(profile).call).send(:min_calories)
    expect(plan.target_kcal).to be >= floor.round
    expect(plan.target_kcal).to be > (previous.target_kcal * 0.1).round
  end

  it "is idempotent: regenerating the same week updates the existing plan instead of creating a second one" do
    profile = create(:profile)
    described_class.new(profile.user, week: 1).call

    expect do
      described_class.new(profile.user, week: 1, delta_kcal_pct: 0.1).call
    end.not_to change(profile.user.nutrition_plans, :count)
  end
end
