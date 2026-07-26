# frozen_string_literal: true

module Rules
  module CheckinRules
    # R1 — Stalled in a deficit: rate above the stall threshold for the trend
    # window with high adherence → reduce calories.
    class RuleR1 < Base
      def self.priority = 40

      def applies?
        ctx.goal == "lose_fat" &&
          ctx.weight_trend_pct.to_f > cfg["stall_rate_pct_per_week"] &&
          adherence_high? &&
          ctx.weeks_since_last_adjustment.to_i >= cfg["hysteresis_weeks"]
      end

      def adjustment
        build_adjustment(
          rule: "R1",
          delta_kcal_pct: -cfg["calorie_adjust_pct"],
          delta_volume_pct: 0.0,
          notes_key: "rules.adjustments.r1"
        )
      end
    end
  end
end
