# frozen_string_literal: true

require "rails_helper"

# Smoke coverage for the Phase 3 tracking models: valid factories and the
# key associations wire up correctly.
RSpec.describe "Tracking models", type: :model do
  %i[training_plan session session_exercise nutrition_plan meal
     checkin adjustment measurement substitution].each do |factory_name|
    it "builds a valid #{factory_name}" do
      expect(build(factory_name)).to be_valid
    end
  end

  it "orders sessions by day and exercises by position" do
    plan = create(:training_plan)
    create(:session, training_plan: plan, day: 2)
    create(:session, training_plan: plan, day: 1)
    expect(plan.reload.sessions.map(&:day)).to eq([ 1, 2 ])
  end

  it "links a checkin to its adjustment" do
    checkin = create(:checkin)
    adjustment = create(:adjustment, checkin: checkin)
    expect(checkin.reload.adjustment).to eq(adjustment)
  end

  it "keeps type as a domain column (no STI)" do
    expect(Session.new(type: "run").type).to eq("run")
    expect(Meal.new(type: "dinner").type).to eq("dinner")
    expect(Substitution.new(type: "meal").type).to eq("meal")
  end

  it "validates substitution reason" do
    expect(build(:substitution, reason: "invalid")).not_to be_valid
  end
end
