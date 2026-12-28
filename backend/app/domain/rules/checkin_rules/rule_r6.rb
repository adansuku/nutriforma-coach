# frozen_string_literal: true

module Rules
  module CheckinRules
    # R6 — Diet break: prolonged deficit, or high hunger + low energy together.
    # Move to maintenance for a week or two (signalled via notes_key; the
    # calorie move to maintenance is applied by the service using the delta).
    class RuleR6 < Base
      def self.priority = 30

      def applies?
        long_deficit? || (ctx.hunger.to_i >= 4 && ctx.energy.to_i <= 2)
      end

      def adjustment
        build_adjustment(rule: "R6", delta_kcal_pct: 0.0, delta_volume_pct: 0.0,
                       notes_key: "rules.adjustments.r6")
      end

      private

      def long_deficit?
        ctx.weeks_in_deficit.to_i >= cfg["diet_break_weeks"]
      end
    end
  end
end
