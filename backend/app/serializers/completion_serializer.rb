# frozen_string_literal: true

# Completion state of a plan row (docs/03-api → completion endpoints).
# Takes a { entity_id => Completion } lookup so plan serializers can call it
# per row without extra queries.
class CompletionSerializer
  def self.state(completions, entity_id)
    completion = completions[entity_id]
    { completed: !completion.nil?, completed_at: completion&.completed_at }
  end

  # PUT|DELETE /v1/session-exercises/:id/completion
  def self.exercise(session_exercise, completions)
    { session_exercise_id: session_exercise.id }
      .merge(state(completions, session_exercise.id))
      .merge(session: { id: session_exercise.session_id }.merge(state(completions, session_exercise.session_id)))
  end

  # PUT|DELETE /v1/sessions/:id/completion
  def self.session(session, completions)
    { session_id: session.id }.merge(state(completions, session.id))
  end

  # PUT|DELETE /v1/meals/:id/completion
  def self.meal(meal, completions)
    intake = DayIntakeQuery.new(meal.nutrition_plan, completions: completions).for_day(meal.day)
    { meal_id: meal.id }.merge(state(completions, meal.id)).merge(intake: intake)
  end
end
