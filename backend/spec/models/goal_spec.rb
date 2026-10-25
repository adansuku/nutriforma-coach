# frozen_string_literal: true

require "rails_helper"

RSpec.describe Goal, type: :model do
  it "builds a valid goal" do
    expect(build(:goal)).to be_valid
  end

  it "requires a target_date" do
    expect(build(:goal, target_date: nil)).not_to be_valid
  end

  it "rejects an unknown status" do
    expect(build(:goal, status: "unknown")).not_to be_valid
  end

  it "rejects a target_date in the past" do
    expect(build(:goal, target_date: Date.current - 1.day)).not_to be_valid
  end

  it "rejects a target_date of today" do
    expect(build(:goal, target_date: Date.current)).not_to be_valid
  end

  it "belongs to a profile and can have many phases" do
    goal = create(:goal)
    phase = create(:phase, goal: goal)
    expect(goal.reload.phases).to contain_exactly(phase)
  end

  it "is destroyed along with its profile" do
    profile = create(:profile)
    goal = create(:goal, profile: profile)
    profile.destroy!
    expect(Goal.exists?(goal.id)).to be false
  end
end
