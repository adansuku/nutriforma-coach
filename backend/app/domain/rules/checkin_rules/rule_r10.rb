# frozen_string_literal: true

module Rules
  module CheckinRules
    # R10 — Poor digestion: swap problematic recipes without touching calories
    # (comfort priority). Bloating high or transit off signals it.
    class RuleR10 < Base
      def self.priority = 61

      def applies?
        ctx.digest_bloating.to_i >= 2 || transit_off?
      end

      def adjustment
        build_adjustment(rule: "R10", delta_kcal_pct: 0.0, delta_volume_pct: 0.0,
                       notes_key: "rules.adjustments.r10")
      end

      private

      # Bristol 1-2 (constipation) or 6-7 (loose) are "off".
      def transit_off?
        t = ctx.digest_transit.to_i
        t.between?(1, 2) || t.between?(6, 7)
      end
    end
  end
end
