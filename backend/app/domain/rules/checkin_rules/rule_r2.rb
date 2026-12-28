# frozen_string_literal: true

module Rules
  module CheckinRules
    # R2 — Low adherence: don't touch calories; the problem is execution, not
    # the plan. Suggest simplifying.
    class RuleR2 < Base
      def self.priority = 20

      def applies?
        !adherence_high?
      end

      def adjustment
        build_adjustment(rule: "R2", delta_kcal_pct: 0.0, delta_volume_pct: 0.0,
                       notes_key: "rules.adjustments.r2")
      end
    end
  end
end
