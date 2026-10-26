# frozen_string_literal: true

module Rules
  # Computes BMR, total daily energy expenditure and the calorie target for a
  # goal. Pure Ruby: takes a plain data struct, returns numbers. All tunable
  # values come from Rules::Config. See docs/05-reglas/motor-reglas.md §1.
  #
  # `athlete` is a value object responding to:
  #   weight, height, age, sex ("male"/"female"), body_fat_pct (nil ok),
  #   goal, weekly_exercise_kcal
  class CalorieCalculator
    def initialize(athlete, config: Config.default)
      @athlete = athlete
      @config = config
    end

    # Basal metabolic rate. Katch-McArdle when body fat is known, else
    # Mifflin-St Jeor.
    def bmr
      if @athlete.body_fat_known?
        370 + (21.6 * lean_body_mass)
      else
        mifflin_st_jeor
      end
    end

    # Total daily energy expenditure = NEAT + exercise.
    def tdee
      neat = bmr * @config.get("calories", "neat_factor")
      neat + (@athlete.weekly_exercise_kcal.to_f / 7.0)
    end

    # Calorie target for the athlete's goal, clamped by the safety floor.
    def target
      adjustment = @config.get("goal_energy_adjustment", @athlete.goal)
      raw = tdee * (1 + adjustment)
      [ raw, min_calories ].max.round
    end

    # Target for the next week when there's a prior plan: the check-in's
    # adjustment delta applies incrementally to last week's target, not a
    # fresh TDEE-based calculation — same safety floor as `target`. See
    # NUTRI-021 / context/decisions/incremental-weekly-adjustment.md.
    def target_with_delta(previous_kcal, delta_kcal_pct)
      raw = previous_kcal * (1 + delta_kcal_pct)
      [ raw, min_calories ].max.round
    end

    def lean_body_mass
      @athlete.weight * (1 - (@athlete.body_fat_pct.to_f / 100.0))
    end

    private

    def mifflin_st_jeor
      base = (10 * @athlete.weight) + (6.25 * @athlete.height) - (5 * @athlete.age)
      @athlete.sex == "female" ? base - 161 : base + 5
    end

    # Floor from minimum energy availability (kcal/kg lean mass) + exercise.
    def min_calories
      return 0 unless @athlete.body_fat_known?

      min_ea = @config.get("calories", "min_energy_availability")
      (min_ea * lean_body_mass) + (@athlete.weekly_exercise_kcal.to_f / 7.0)
    end
  end
end
