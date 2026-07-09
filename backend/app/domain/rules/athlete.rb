# frozen_string_literal: true

module Rules
  # Plain value object the engine works with. Decouples the rules logic from
  # the ActiveRecord Profile model — a service object builds this from a
  # Profile, and the engine never touches the database.
  Athlete = Data.define(
    :weight, :height, :age, :sex, :body_fat_pct,
    :goal, :sport, :level, :days_per_week, :session_minutes, :equipment,
    :weekly_exercise_kcal
  ) do
    # True when a usable body-fat percentage is available.
    def body_fat_known?
      body_fat_pct.present? && body_fat_pct.positive?
    end
  end
end
