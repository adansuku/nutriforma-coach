# frozen_string_literal: true

module Rules
  module CheckinRules
    # R8 — Deload: high effort with poor performance → deload week
    # (volume down; intensity handled downstream).
    class RuleR8 < Base
      def self.priority = 12

      def applies?
        ctx.rpe.to_i >= cfg["deload_rpe_min"] &&
          ctx.performance.to_i <= cfg["deload_performance_max"]
      end

      def adjustment
        build_adjustment(rule: "R8", delta_kcal_pct: 0.0, delta_volume_pct: -0.5,
                       notes_key: "rules.adjustments.r8")
      end
    end
  end
end
