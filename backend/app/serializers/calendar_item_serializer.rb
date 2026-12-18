# frozen_string_literal: true

# Sessions and meals of a client's calendar as the coach sees them
# (NUTRI-048, docs/03-api → §13): dated, with their trace (origin,
# source_block_id, calendar_operation_id) and whether the client
# completed them (NUTRI-054: sessions also skipped / feedback). A meal's `time` is its own, else the client's schedule.
class CalendarItemSerializer
  SESSION_FIELDS = %i[id training_plan_id day position type name sport notes duration_minutes origin source_block_id
                      calendar_operation_id allow_substitutions].freeze
  EXERCISE_FIELDS = %i[sets reps rpe rest_seconds position duration_seconds distance_m intensity rounds notes
                       metrics].freeze
  MEAL_FIELDS = %i[id nutrition_plan_id day position type servings notes origin source_block_id
                   calendar_operation_id allow_substitutions].freeze

  # The days from..to (every date, empty ones too).
  def self.days(query)
    times = meal_times(query.client)
    sessions = query.sessions.group_by { |session| session.read_attribute("on_date") }
    meals = query.meals.group_by { |meal| meal.read_attribute("on_date") }
    (query.from..query.to).map do |date|
      { date: date.iso8601,
        sessions: sessions.fetch(date, []).map { |session| session(session, date, query.completed, query.feedbacks) },
        meals: sort_meals(meals.fetch(date, []), times).map { |meal| meal(meal, date, query.completed, times) } }
    end
  end

  def self.session(session, date, completed, feedbacks)
    done = completed.include?(session.id)
    SESSION_FIELDS.index_with { |field| session.public_send(field) }.merge(
      date: date&.iso8601, completed: done, **SessionFeedbackSerializer.state(feedbacks, session.id, completed: done),
      exercises: session.session_exercises.map { |row| exercise(row) }
    )
  end

  def self.meal(meal, date, completed, times)
    MEAL_FIELDS.index_with { |field| meal.public_send(field) }.merge(
      date: date&.iso8601, time: meal.time || times[meal.type], completed: completed.include?(meal.id),
      recipe: RecipeSerializer.list(meal.recipe)
    )
  end

  # A single item after an edit: its date and completion looked up.
  def self.edited_session(session)
    session(session, date_of(session.training_plan, session.day), completed_ids(session),
            SessionFeedback.by_session(session.training_plan.user_id, session.id))
  end

  def self.edited_meal(meal)
    meal(meal, date_of(meal.nutrition_plan, meal.day), completed_ids(meal), meal_times(meal.nutrition_plan.user))
  end

  def self.exercise(row)
    { session_exercise_id: row.id, exercise: ExerciseSerializer.call(row.exercise) }
      .merge(EXERCISE_FIELDS.index_with { |field| row.public_send(field) })
  end

  def self.meal_times(client)
    client&.profile&.resolved_meal_times || Meal::DEFAULT_TIMES
  end

  def self.sort_meals(meals, times)
    meals.sort_by.with_index { |meal, index| [ meal.time || times.fetch(meal.type, "99:99"), meal.position, index ] }
  end

  def self.date_of(plan, day)
    plan.starts_on && day && (plan.starts_on + (day - 1))
  end

  def self.completed_ids(item)
    Completion.where(entity_id: item.id).pluck(:entity_id).to_set
  end
  private_class_method :exercise, :meal_times, :sort_meals, :date_of, :completed_ids
end
