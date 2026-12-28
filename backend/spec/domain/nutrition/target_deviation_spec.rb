# frozen_string_literal: true

require "rails_helper"

# NUTRI-052: deviation of a block's totals from its target (pure Ruby).
RSpec.describe Nutrition::TargetDeviation do
  let(:actual) { { kcal: 2100, protein: 140.0, carbs: 230.0, fat: 70.0, fiber_g: 30.0 } }

  it "gives actual, target, diff, percent and level for the keys the target sets only" do
    result = described_class.call(actual: actual, target: { "kcal" => 2000, "protein" => 150.0 })

    expect(result).to eq(
      kcal: { actual: 2100, target: 2000, diff: 100, percent: 5.0, level: :ok },
      protein: { actual: 140.0, target: 150.0, diff: -10.0, percent: -6.7, level: :warn }
    )
  end

  it "bands the level at ±5 % ok, ±10 % warn and off beyond" do
    levels = [ 1900, 1898, 1800, 1798, 2202 ].map do |kcal|
      described_class.call(actual: actual.merge(kcal: kcal), target: { kcal: 2000 })[:kcal][:level]
    end

    expect(levels).to eq(%i[ok warn warn off off])
  end

  it "has no percent for a zero target: ok only when the actual is zero too" do
    result = described_class.call(actual: actual.merge(fat: 0.0), target: { "carbs" => 0, "fat" => 0 })

    expect(result[:carbs]).to include(percent: nil, diff: 230.0, level: :off)
    expect(result[:fat]).to include(percent: nil, diff: 0.0, level: :ok)
  end

  it "is empty without a target" do
    expect(described_class.call(actual: actual, target: nil)).to eq({})
  end
end
