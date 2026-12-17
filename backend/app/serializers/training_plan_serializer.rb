# frozen_string_literal: true

# Serializer for a training plan (docs/03-api → /training-plans).
# completions: { entity_id => Completion } of the plan, loaded in one query.
# Calendar fields (NUTRI-023): ends_on, today_day, period, days (7 entries,
# explicit rest) and each session's date — see Rules::PlanCalendar.
# NUTRI-048: who wrote the plan (origin, source_block_id); a day may hold
# several sessions (`session_ids`, by position; `session_id` is the first);
# a session carries its name, sport, notes, position and origin, and each
# exercise every prescription column.
# NUTRI-107: `guide` explains an engine run (see RunSessionGuideSerializer).
class TrainingPlanSerializer
  EXERCISE_FIELDS = %i[sets reps rpe rest_seconds position duration_seconds distance_m intensity rounds notes
                       metrics].freeze

  def self.list(plan)
    { id: plan.id, starts_on: plan.starts_on, ends_on: PlanCalendarSerializer.ends_on(plan),
      week: plan.week, status: plan.status, origin: plan.origin, source_block_id: plan.source_block_id }
  end

  def self.detail(plan, completions: Completion.for_plan(plan).by_entity)
    calendar = PlanCalendarSerializer.calendar(plan)
    sessions = plan.sessions.includes(session_exercises: :exercise).to_a
    guides = RunSessionGuideSerializer.new(plan)
    list(plan)
      .merge(PlanCalendarSerializer.detail(calendar, days: training_days(calendar, sessions)))
      .merge(sessions: sessions.map { |s| session(s, calendar, completions, guides) })
  end

  # The calendar's days with session_id (first of the day) and session_ids.
  def self.training_days(calendar, sessions)
    return nil unless calendar

    by_day = sessions.reject { |s| s.day.nil? }.group_by(&:day).transform_values { |list| list.map(&:id) }
    calendar.training_days(by_day.transform_values(&:first)).map do |entry|
      entry.merge(session_ids: by_day.fetch(entry[:day], []))
    end
  end

  def self.session(session, calendar, completions, guides)
    {
      id: session.id, day: session.day, date: PlanCalendarSerializer.date(calendar, session.day),
      type: session.type, duration_minutes: session.duration_minutes,
      name: session.name, sport: session.sport, notes: session.notes, position: session.position,
      origin: session.origin,
      guide: guides.call(session, date: calendar&.date_for(session.day)),
      **CompletionSerializer.state(completions, session.id),
      exercises: session.session_exercises.map { |se| exercise(se, completions) }
    }
  end

  def self.exercise(session_exercise, completions)
    { session_exercise_id: session_exercise.id, exercise: ExerciseSerializer.call(session_exercise.exercise) }
      .merge(EXERCISE_FIELDS.index_with { |field| session_exercise.public_send(field) })
      .merge(CompletionSerializer.state(completions, session_exercise.id))
  end
  private_class_method :training_days, :session, :exercise
end
