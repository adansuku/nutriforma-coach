# frozen_string_literal: true

# Generates and persists a weekly TrainingPlan for a user, bridging the rules
# engine (pure) with the database (exercises in, plan out).
class GenerateTrainingPlan
  def initialize(user, week: nil, config: Rules::Config.default)
    @user = user
    @week = week
    @config = config
  end

  def call
    athlete = BuildAthlete.new(profile, config: @config).call
    draft = Rules::TrainingPlanBuilder.new(
      athlete, exercise_candidates, excluded_muscle_groups: excluded_muscle_groups, config: @config
    ).call

    persist(draft)
  end

  private

  def profile
    @user.profile || (raise ActiveRecord::RecordNotFound, "Profile required")
  end

  # Published exercises as plain candidates for the builder.
  def exercise_candidates
    Exercise.published.select(:id, :type, :sport, :level, :equipment, :muscle_group)
  end

  # R11 (safety): exclude exercises for the profile's active injury zones.
  # Same InjuryZoneMap used by ProcessCheckin, applied independently here so
  # newly-generated plans always respect current injuries, not just the week
  # a check-in happens to run.
  def excluded_muscle_groups
    Rules::InjuryZoneMap.for_areas(profile.injuries.pluck(:area))
  end

  def persist(draft)
    ActiveRecord::Base.transaction do
      plan = @user.training_plans.create!(starts_on: Date.current, week: next_week, status: "active")
      draft.sessions.each do |s|
        session = plan.sessions.create!(day: s.day, type: s.type, duration_minutes: s.duration_minutes)
        s.exercises.each do |e|
          session.session_exercises.create!(
            exercise_id: e.exercise_id, sets: e.sets, reps: e.reps,
            rpe: e.rpe, rest_seconds: e.rest_seconds, position: e.position
          )
        end
      end
      plan
    end
  end

  def next_week
    @week || ((@user.training_plans.maximum(:week) || 0) + 1)
  end
end
