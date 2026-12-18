# frozen_string_literal: true

require "rails_helper"

RSpec.describe Checkins::AdjustmentScaling do
  it "scales servings by the kcal percent, rounded to 0.01 with a floor" do
    expect(described_class.servings(1.0, -8)).to eq(0.92)
    expect(described_class.servings(1.5, 5)).to eq(1.58)
    expect(described_class.servings(0.01, -20)).to eq(0.01)
    expect(described_class.servings(nil, 5)).to be_nil
  end

  it "scales plan targets to whole numbers" do
    expect(described_class.target(2000, -10)).to eq(1800)
    expect(described_class.target(150.5, 10)).to eq(166)
    expect(described_class.target(nil, 10)).to be_nil
  end

  it "scales sets and minutes by the volume fraction, never below 1" do
    expect(described_class.volume(4, -0.3)).to eq(3)
    expect(described_class.volume(1, -0.6)).to eq(1)
    expect(described_class.volume(45, 0.1)).to eq(50)
    expect(described_class.volume(nil, 0.1)).to be_nil
  end
end
