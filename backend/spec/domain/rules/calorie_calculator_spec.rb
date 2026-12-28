# frozen_string_literal: true

require "rails_helper"

RSpec.describe Rules::CalorieCalculator do
  def athlete(overrides = {})
    defaults = {
      weight: 78.0, height: 178.0, age: 34, sex: "male", body_fat_pct: nil,
      goal: "lose_fat", sport: "trail", level: "intermediate",
      days_per_week: 4, session_minutes: 45, equipment: "gym",
      weekly_exercise_kcal: 2100
    }
    Rules::Athlete.new(**defaults.merge(overrides))
  end

  describe "#bmr" do
    it "uses Mifflin-St Jeor when body fat is unknown (male)" do
      # 10*78 + 6.25*178 - 5*34 + 5 = 1727.5
      expect(described_class.new(athlete).bmr).to be_within(0.5).of(1727.5)
    end

    it "applies the female offset" do
      bmr = described_class.new(athlete(sex: "female")).bmr
      expect(bmr).to be_within(0.5).of(1561.5) # 1727.5 - 166 delta (+5 vs -161)
    end

    it "uses Katch-McArdle when body fat is known" do
      # LBM = 78 * 0.85 = 66.3 ; 370 + 21.6*66.3 = 1802.08
      calc = described_class.new(athlete(body_fat_pct: 15))
      expect(calc.bmr).to be_within(0.5).of(1802.08)
    end
  end

  describe "#target" do
    it "applies the goal deficit for lose_fat" do
      calc = described_class.new(athlete)
      expect(calc.target).to be < calc.tdee.round
    end

    it "applies a surplus for strength" do
      calc = described_class.new(athlete(goal: "strength"))
      expect(calc.target).to be > calc.tdee.round
    end

    it "keeps maintenance for performance" do
      calc = described_class.new(athlete(goal: "performance"))
      expect(calc.target).to eq(calc.tdee.round)
    end
  end
end
