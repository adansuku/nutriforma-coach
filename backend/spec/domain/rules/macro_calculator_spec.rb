# frozen_string_literal: true

require "rails_helper"

RSpec.describe Rules::MacroCalculator do
  def athlete(overrides = {})
    Rules::Athlete.new(
      weight: 80.0, height: 178.0, age: 34, sex: "male", body_fat_pct: nil,
      goal: "lose_fat", sport: "trail", level: "intermediate",
      days_per_week: 4, session_minutes: 45, equipment: "gym",
      weekly_exercise_kcal: 2100, **overrides
    )
  end

  it "sets high protein in a deficit (2.2 g/kg default)" do
    macros = described_class.new(athlete, 2000).call
    expect(macros.protein_g).to eq((2.2 * 80).round) # 176
  end

  it "fills carbs with the remaining calories" do
    macros = described_class.new(athlete, 2000).call
    total = (macros.protein_g * 4) + (macros.carbs_g * 4) + (macros.fat_g * 9)
    expect(total).to be_within(10).of(2000)
  end

  it "never returns negative carbs" do
    macros = described_class.new(athlete, 800).call
    expect(macros.carbs_g).to be >= 0
  end

  it "respects the fat floor" do
    macros = described_class.new(athlete, 1500).call
    expect(macros.fat_g).to be >= (0.6 * 80).round
  end
end
