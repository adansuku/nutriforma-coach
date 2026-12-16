# frozen_string_literal: true

# Serializer for a training plan (docs/03-api → /training-plans).
# completions: { entity_id => Completion } of the plan, loaded in one query.
class TrainingPlanSerializer
  def self.list(plan)
    { id: plan.id, starts_on: plan.starts_on, week: plan.week, status: plan.status }
  end

  def self.detail(plan, completions: Completion.for_plan(plan).by_entity)
    list(plan).merge(
      sessions: plan.sessions.map do |s|
        {
          id: s.id, day: s.day, type: s.type, duration_minutes: s.duration_minutes,
          **CompletionSerializer.state(completions, s.id),
          exercises: s.session_exercises.map do |se|
            {
              session_exercise_id: se.id, exercise: ExerciseSerializer.call(se.exercise),
              sets: se.sets, reps: se.reps, rpe: se.rpe,
              rest_seconds: se.rest_seconds, position: se.position,
              **CompletionSerializer.state(completions, se.id)
            }
          end
        }
      end
    )
  end
end
