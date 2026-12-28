# frozen_string_literal: true

module Rules
  module CheckinRules
    # R4 — Surplus control (strength goal): gaining too fast → trim calories;
    # not gaining with good adherence → add calories.
    class RuleR4 < Base
      def self.priority = 42

      def applies?
        ctx.goal == "strength" && (gaining_too_fast? || not_gaining?)
      end

      def adjustment
        delta = gaining_too_fast? ? -cfg["calorie_adjust_pct"] : cfg["calorie_adjust_pct"]
        build_adjustment(rule: "R4", delta_kcal_pct: delta, delta_volume_pct: 0.0,
                       notes_key: "rules.adjustments.r4")
      end

      private

      def gaining_too_fast?
        ctx.weight_trend_pct.to_f > 0.5
      end

      def not_gaining?
        ctx.weight_trend_pct.to_f < 0.25 && adherence_high?
      end
    end
  end
end
