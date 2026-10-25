# frozen_string_literal: true

require "rails_helper"

RSpec.describe Rules::AdjustmentEngine do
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

  def rule_of(ctx)
    described_class.new(ctx).call.rule
  end

  describe "individual rules" do
    it "R1 fires on a stall in a deficit with high adherence" do
      adj = described_class.new(context(weight_trend_pct: -0.1)).call
      expect(adj.rule).to eq("R1")
      expect(adj.delta_kcal_pct).to be < 0
    end

    it "R2 fires (and blocks calorie changes) on low adherence" do
      adj = described_class.new(context(adherence_pct: 60, weight_trend_pct: -0.1)).call
      expect(adj.rule).to eq("R2")
      expect(adj.delta_kcal_pct).to eq(0.0)
    end

    it "R3 fires when losing too fast" do
      expect(rule_of(context(weight_trend_pct: -1.5))).to eq("R3")
    end

    it "R7 fires on fatigue (low energy + low sleep)" do
      adj = described_class.new(context(energy: 2, sleep: 2)).call
      expect(adj.rule).to eq("R7")
      expect(adj.delta_volume_pct).to be < 0
    end

    it "R10 fires on poor digestion" do
      expect(rule_of(context(weight_trend_pct: -0.6, digest_bloating: 3, adherence_pct: 90))).to eq("R10")
    end

    it "R11 fires on a new injury and carries the excluded muscle groups" do
      adj = described_class.new(context(injured_muscle_groups: %w[legs])).call
      expect(adj.rule).to eq("R11")
      expect(adj.excluded_muscle_groups).to eq(%w[legs])
      expect(adj.delta_kcal_pct).to eq(0.0)
    end

    it "returns a no-op when nothing applies" do
      adj = described_class.new(context(weight_trend_pct: -0.6)).call
      expect(adj.applied?).to be(false)
    end
  end

  describe "meta-rules" do
    it "prioritizes safety (R11) over recovery (R7)" do
      # Both a new injury and fatigue conditions hold; safety must win.
      ctx = context(injured_muscle_groups: %w[legs], energy: 2, sleep: 2)
      expect(rule_of(ctx)).to eq("R11")
    end

    it "prioritizes safety (R11) over deload (R8)" do
      ctx = context(injured_muscle_groups: %w[legs], rpe: 9, performance: 1)
      expect(rule_of(ctx)).to eq("R11")
    end

    it "R11 coexists with a calorie rule (R1) — R11 governs, but R1 would apply too" do
      # R11 governs the single-adjustment API (#call), but the underlying
      # meta-rule is "at most one calorie adjustment" — R11 doesn't touch
      # calories, so nothing here contradicts R1 firing in the same context.
      ctx = context(injured_muscle_groups: %w[legs], weight_trend_pct: -0.1)
      governing = described_class.new(ctx).call
      matches = described_class.new(ctx).evaluate

      expect(governing.rule).to eq("R11")
      expect(matches.map(&:rule)).to include("R1")
    end

    it "prioritizes recovery (R7) over calorie rules (R1)" do
      # Both fatigue and stall conditions hold; recovery must win.
      ctx = context(energy: 2, sleep: 2, weight_trend_pct: -0.1)
      expect(rule_of(ctx)).to eq("R7")
    end

    it "prioritizes low adherence (R2) over calorie changes" do
      ctx = context(adherence_pct: 50, weight_trend_pct: -0.1)
      expect(rule_of(ctx)).to eq("R2")
    end

    it "caps the calorie delta at the configured maximum" do
      adj = described_class.new(context(weight_trend_pct: -0.1)).call
      expect(adj.delta_kcal_pct.abs).to be <= 0.10
    end

    it "respects hysteresis (no R1 right after an adjustment)" do
      ctx = context(weight_trend_pct: -0.1, weeks_since_last_adjustment: 0)
      expect(rule_of(ctx)).not_to eq("R1")
    end

    it "caps a volume increase to zero during a taper phase (NUTRI-013)" do
      volume_increasing_rule = Class.new(Rules::CheckinRules::Base) do
        def self.priority = 1

        def applies? = true

        def adjustment
          build_adjustment(rule: "FAKE", delta_kcal_pct: 0.0, delta_volume_pct: 0.2,
                         notes_key: "rules.adjustments.r1")
        end
      end
      stub_const("Rules::AdjustmentEngine::RULES", [ volume_increasing_rule ].freeze)

      adj = described_class.new(context(current_phase: "taper")).call
      expect(adj.delta_volume_pct).to eq(0.0)
    end

    it "does not touch a volume reduction during taper (fatigue/deload still apply)" do
      ctx = context(current_phase: "taper", energy: 2, sleep: 2)
      adj = described_class.new(ctx).call
      expect(adj.rule).to eq("R7")
      expect(adj.delta_volume_pct).to be < 0
    end

    it "does not cap volume outside a taper phase" do
      volume_increasing_rule = Class.new(Rules::CheckinRules::Base) do
        def self.priority = 1

        def applies? = true

        def adjustment
          build_adjustment(rule: "FAKE", delta_kcal_pct: 0.0, delta_volume_pct: 0.2,
                         notes_key: "rules.adjustments.r1")
        end
      end
      stub_const("Rules::AdjustmentEngine::RULES", [ volume_increasing_rule ].freeze)

      adj = described_class.new(context(current_phase: "base")).call
      expect(adj.delta_volume_pct).to eq(0.2)
    end
  end
end
