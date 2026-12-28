# frozen_string_literal: true

module Checkins
  # The arithmetic of a coach's weekly adjustment on plan values (NUTRI-061).
  # Pure Ruby. kcal changes come in percent points (-8 = -8 %), volume
  # changes as a fraction (-0.3 = -30 %). nil stays nil.
  module AdjustmentScaling
    SERVING_DECIMALS = 2
    MIN_SERVINGS = 0.01

    module_function

    def servings(value, kcal_pct)
      value && [ (value * kcal_factor(kcal_pct)).round(SERVING_DECIMALS), MIN_SERVINGS ].max
    end

    # A nutrition plan target (kcal or grams of a macro).
    def target(value, kcal_pct)
      value && (value * kcal_factor(kcal_pct)).round
    end

    # Sets of an exercise, or minutes of a session: whole, at least 1.
    def volume(value, volume_delta)
      value && [ (value * (1 + volume_delta.to_f)).round, 1 ].max
    end

    def kcal_factor(kcal_pct)
      1 + (kcal_pct.to_i / 100.0)
    end
  end
end
