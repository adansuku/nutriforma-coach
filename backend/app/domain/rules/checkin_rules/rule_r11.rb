# frozen_string_literal: true

module Rules
  module CheckinRules
    # R11 — New injury/discomfort: top safety priority, above even fatigue
    # (R7) and deload (R8). Doesn't touch calories/volume — its effect is
    # excluding exercises for the affected muscle groups (applied downstream
    # by TrainingPlanBuilder). Zone mapping is PROVISIONAL, see InjuryZoneMap.
    # Escalates to a derivación (see-a-professional) message once the injury
    # has persisted `injury_persistence_weeks` (default 3, PROVISIONAL) —
    # same criterion the doc uses for R10.
    class RuleR11 < Base
      def self.priority = 1

      def applies?
        ctx.injured_muscle_groups.present?
      end

      def adjustment
        build_adjustment(
          rule: "R11",
          delta_kcal_pct: 0.0,
          delta_volume_pct: 0.0,
          notes_key: persistent? ? "rules.adjustments.r11_persistent" : "rules.adjustments.r11",
          excluded_muscle_groups: ctx.injured_muscle_groups
        )
      end

      private

      def persistent?
        ctx.weeks_injury_persisting.to_i >= cfg["injury_persistence_weeks"]
      end
    end
  end
end
