# frozen_string_literal: true

module Rules
  module CheckinRules
    # R7 — Fatigue: low energy and low sleep → reduce training volume this week.
    class RuleR7 < Base
      def self.priority = 11

      def applies?
        ctx.energy.to_i <= cfg["fatigue_energy_max"] &&
          ctx.sleep.to_i <= cfg["fatigue_sleep_max"]
      end

      def adjustment
        build_adjustment(rule: "R7", delta_kcal_pct: 0.0,
                       delta_volume_pct: -cfg["fatigue_volume_reduction"],
                       notes_key: "rules.adjustments.r7")
      end
    end
  end
end
