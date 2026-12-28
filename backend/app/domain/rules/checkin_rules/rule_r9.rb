# frozen_string_literal: true

module Rules
  module CheckinRules
    # R9 — Plan doesn't fit the user's life: consistently completing under the
    # threshold → regenerate with the days actually trained (signal only here).
    class RuleR9 < Base
      def self.priority = 21

      def applies?
        ctx.completion_ratio < cfg["low_completion_ratio"]
      end

      def adjustment
        build_adjustment(rule: "R9", delta_kcal_pct: 0.0, delta_volume_pct: 0.0,
                       notes_key: "rules.adjustments.r9")
      end
    end
  end
end
