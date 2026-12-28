# frozen_string_literal: true

# Builds a Rules::Athlete value object from a persisted Profile. This is the
# bridge between ActiveRecord and the pure rules engine — the engine never
# sees a Profile, only an Athlete.
class BuildAthlete
  # METs-based rough weekly exercise kcal, using config METs and the profile's
  # declared availability.
  def initialize(profile, config: Rules::Config.default)
    @profile = profile
    @config = config
  end

  def call
    Rules::Athlete.new(
      weight: @profile.weight, height: @profile.height, age: @profile.age,
      sex: @profile.sex, body_fat_pct: @profile.body_fat_pct,
      goal: @profile.goal, sport: @profile.sport, level: @profile.level,
      days_per_week: @profile.days_per_week, session_minutes: @profile.session_minutes,
      equipment: @profile.equipment,
      weekly_exercise_kcal: weekly_exercise_kcal
    )
  end

  private

  # Estimate weekly exercise kcal: MET * weight(kg) * hours, summed over the
  # week's sessions. Uses the sport's MET as an approximation.
  def weekly_exercise_kcal
    met = @config.get("calories", "mets", met_key)
    hours_per_session = @profile.session_minutes.to_f / 60.0
    (met * @profile.weight.to_f * hours_per_session * @profile.days_per_week.to_i).round
  end

  # Gym is strength work (NUTRI-115) and uses its MET.
  # PROVISIONAL (NUTRI-049): the other sports without their own MET in the
  # rules config (boxing, padel, hyrox… — not engine-supported in MVP 1) fall
  # back to the strength MET too, pending values from the expert partner.
  def met_key
    case @profile.sport
    when "trail" then "trail"
    when "road" then "run_easy"
    else "strength"
    end
  end
end
