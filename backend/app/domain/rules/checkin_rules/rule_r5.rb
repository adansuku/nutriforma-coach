# frozen_string_literal: true

module Rules
  module CheckinRules
    # R5 — Sustained high hunger in a deficit: keep calories, raise protein and
    # fiber (handled downstream via the notes_key advice). Comfort priority.
    class RuleR5 < Base
      def self.priority = 60

      def applies?
        ctx.goal == "lose_fat" && ctx.hunger.to_i >= 4
      end

      def adjustment
        build_adjustment(rule: "R5", delta_kcal_pct: 0.0, delta_volume_pct: 0.0,
                       notes_key: "rules.adjustments.r5")
      end
    end
  end
end
