# frozen_string_literal: true

require "rails_helper"

RSpec.describe Phase, type: :model do
  it "builds a valid phase" do
    expect(build(:phase)).to be_valid
  end

  it "rejects an unknown phase_type" do
    expect(build(:phase, phase_type: "unknown")).not_to be_valid
  end

  it "belongs to a goal" do
    goal = create(:goal)
    phase = create(:phase, goal: goal)
    expect(phase.goal).to eq(goal)
  end
end
