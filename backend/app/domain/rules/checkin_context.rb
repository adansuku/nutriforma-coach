# frozen_string_literal: true

module Rules
  # Plain input for the adjustment engine. A service object builds this from a
  # Checkin plus recent history, so the rules never touch the database.
  #
  # weight_trend_pct: weekly % change over the trend window (negative = losing)
  # weeks_in_deficit: consecutive weeks the user has been in a deficit
  # weeks_since_last_adjustment: for hysteresis
  CheckinContext = Data.define(
    :goal,
    :adherence,          # 1-5 scale (or % — see adherence_pct)
    :adherence_pct,      # 0-100
    :weight_trend_pct,   # %/week
    :energy, :hunger, :sleep, :rpe, :performance,
    :digest_bloating, :digest_transit,
    :weeks_in_deficit,
    :weeks_since_last_adjustment,
    :workouts_done, :workouts_planned
  ) do
    def completion_ratio
      return 1.0 if workouts_planned.to_i.zero?

      workouts_done.to_f / workouts_planned
    end
  end
end
