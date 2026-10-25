# frozen_string_literal: true

# Serializer for a date-bound goal (docs/03-api → /profiles/goals).
class GoalSerializer
  def self.call(goal)
    {
      id: goal.id,
      profile_id: goal.profile_id,
      event_type: goal.event_type,
      target_date: goal.target_date,
      target_metric: goal.target_metric,
      starting_level: goal.starting_level,
      priority: goal.priority,
      status: goal.status
    }
  end
end
