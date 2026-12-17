# frozen_string_literal: true

# Serializer for a training plan (docs/03-api → /training-plans).
# completions: { entity_id => Completion } of the plan, loaded in one query.
# Calendar fields (NUTRI-023): ends_on, today_day, period, days (7 entries,
# explicit rest) and each session's date — see Rules::PlanCalendar.
class TrainingPlanSerializer
  def self.list(plan)
    { id: plan.id, starts_on: plan.starts_on, ends_on: PlanCalendarSerializer.ends_on(plan),
      week: plan.week, status: plan.status }
  end

  def self.detail(plan, completions: Completion.for_plan(plan).by_entity)
    calendar = PlanCalendarSerializer.calendar(plan)
    sessions = plan.sessions.includes(session_exercises: :exercise).to_a
    list(plan)
      .merge(PlanCalendarSerializer.detail(calendar, days: calendar&.training_days(session_ids_by_day(sessions))))
      .merge(sessions: sessions.map { |s| session(s, calendar, completions) })
  end

  # First session of each day (the builder plans at most one per day).
  def self.session_ids_by_day(sessions)
    sessions.reject { |s| s.day.nil? }.group_by(&:day).transform_values { |list| list.first.id }
  end

  def self.session(session, calendar, completions)
    {
      id: session.id, day: session.day, date: PlanCalendarSerializer.date(calendar, session.day),
      type: session.type, duration_minutes: session.duration_minutes,
      **CompletionSerializer.state(completions, session.id),
      exercises: session.session_exercises.map { |se| exercise(se, completions) }
    }
  end

  def self.exercise(session_exercise, completions)
    {
      session_exercise_id: session_exercise.id, exercise: ExerciseSerializer.call(session_exercise.exercise),
      sets: session_exercise.sets, reps: session_exercise.reps, rpe: session_exercise.rpe,
      rest_seconds: session_exercise.rest_seconds, position: session_exercise.position,
      **CompletionSerializer.state(completions, session_exercise.id)
    }
  end
  private_class_method :session_ids_by_day, :session, :exercise
end
