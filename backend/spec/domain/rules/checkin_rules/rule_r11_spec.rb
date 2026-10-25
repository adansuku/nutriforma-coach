# frozen_string_literal: true

require "rails_helper"

RSpec.describe Rules::CheckinRules::RuleR11 do
  def context(overrides = {})
    defaults = {
      goal: "lose_fat", adherence: 5, adherence_pct: 90,
      weight_trend_pct: -0.6, energy: 3, hunger: 3, sleep: 3, rpe: 6, performance: 3,
      digest_bloating: 0, digest_transit: 4,
      weeks_in_deficit: 3, weeks_since_last_adjustment: 3,
      workouts_done: 4, workouts_planned: 4,
      injured_muscle_groups: [], weeks_injury_persisting: 0, current_phase: nil
    }
    Rules::CheckinContext.new(**defaults.merge(overrides))
  end

  describe "#applies?" do
    it "is false when there are no injured muscle groups" do
      rule = described_class.new(context)
      expect(rule.applies?).to be(false)
    end

    it "is true when there is at least one injured muscle group" do
      rule = described_class.new(context(injured_muscle_groups: %w[legs]))
      expect(rule.applies?).to be(true)
    end
  end

  describe "#adjustment" do
    it "carries the excluded muscle groups from the context, no calorie/volume change" do
      rule = described_class.new(context(injured_muscle_groups: %w[legs core]))
      adj = rule.adjustment

      expect(adj.rule).to eq("R11")
      expect(adj.delta_kcal_pct).to eq(0.0)
      expect(adj.delta_volume_pct).to eq(0.0)
      expect(adj.excluded_muscle_groups).to eq(%w[legs core])
      expect(adj.notes_key).to eq("rules.adjustments.r11")
    end

    it "uses the base notes_key below the persistence threshold" do
      rule = described_class.new(context(injured_muscle_groups: %w[legs], weeks_injury_persisting: 2))
      expect(rule.adjustment.notes_key).to eq("rules.adjustments.r11")
    end

    it "escalates to the persistent notes_key at the configured threshold" do
      rule = described_class.new(context(injured_muscle_groups: %w[legs], weeks_injury_persisting: 3))
      expect(rule.adjustment.notes_key).to eq("rules.adjustments.r11_persistent")
    end

    it "stays escalated beyond the threshold" do
      rule = described_class.new(context(injured_muscle_groups: %w[legs], weeks_injury_persisting: 6))
      expect(rule.adjustment.notes_key).to eq("rules.adjustments.r11_persistent")
    end
  end

  describe "priority" do
    it "has the lowest (highest-priority) value in the engine" do
      expect(described_class.priority).to be < Rules::CheckinRules::RuleR7.priority
      expect(described_class.priority).to be < Rules::CheckinRules::RuleR8.priority
    end
  end
end
