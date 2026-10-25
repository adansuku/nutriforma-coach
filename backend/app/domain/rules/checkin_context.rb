# frozen_string_literal: true

module Rules
  # Plain input for the adjustment engine. A service object builds this from a
  # Checkin plus recent history, so the rules never touch the database.
  #
  # weight_trend_pct: weekly % change over the trend window (negative = losing)
  # weeks_in_deficit: consecutive weeks the user has been in a deficit
  # weeks_since_last_adjustment: for hysteresis
  # injured_muscle_groups: Exercise#muscle_group values to exclude (R11),
  #   derived from the profile's active Injury#area via InjuryZoneMap
  # weeks_injury_persisting: weeks of check-in history since the oldest active
  #   Injury was reported (0 if none) — drives R11's derivación flag
  # current_phase: Phase#phase_type of the profile's active date-bound Goal at
  #   check-in time, or nil if the profile has no Goal (or it has no phase
  #   covering today) — see NUTRI-013, RuleR12 (taper respects volume)
  CheckinContext = Data.define(
    :goal,
    :adherence,          # 1-5 scale (or % — see adherence_pct)
    :adherence_pct,      # 0-100
    :weight_trend_pct,   # %/week
    :energy, :hunger, :sleep, :rpe, :performance,
    :digest_bloating, :digest_transit,
    :weeks_in_deficit,
    :weeks_since_last_adjustment,
    :workouts_done, :workouts_planned,
    :injured_muscle_groups,
    :weeks_injury_persisting,
    :current_phase
  ) do
    def completion_ratio
      return 1.0 if workouts_planned.to_i.zero?

      workouts_done.to_f / workouts_planned
    end
  end
end
