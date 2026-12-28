# frozen_string_literal: true

module Rules
  module CheckinRules
    # R3 — Losing too fast: increase calories to protect lean mass.
    class RuleR3 < Base
      def self.priority = 41

      def applies?
        ctx.weight_trend_pct.to_f < cfg["fast_loss_rate_pct_per_week"]
      end

      def adjustment
        build_adjustment(rule: "R3", delta_kcal_pct: cfg["calorie_adjust_pct"],
                       delta_volume_pct: 0.0, notes_key: "rules.adjustments.r3")
      end
    end
  end
end
