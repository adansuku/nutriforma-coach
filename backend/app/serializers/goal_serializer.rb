# frozen_string_literal: true

# Serializer for a date-bound goal (docs/03-api → /profiles/goals).
class GoalSerializer
  def self.call(goal)
    viability = Rules::ViabilityCheck.call(goal)

    {
      id: goal.id,
      profile_id: goal.profile_id,
      event_type: goal.event_type,
      target_date: goal.target_date,
      target_metric: goal.target_metric,
      starting_level: goal.starting_level,
      priority: goal.priority,
      status: goal.status,
      viability: {
        status: viability.status,
        message: viability.message_key ? I18n.t(viability.message_key) : nil,
        min_weeks_required: viability.min_weeks_required,
        weeks_available: viability.weeks_available
      },
      current_phase: current_phase(goal)
    }
  end

  # Phase containing today, computed from the (preloaded) phases to avoid N+1.
  def self.current_phase(goal)
    today = Date.current
    phase = goal.phases.detect { |p| p.starts_on && p.ends_on && today.between?(p.starts_on, p.ends_on) }
    return nil unless phase

    { phase_type: phase.phase_type, starts_on: phase.starts_on, ends_on: phase.ends_on }
  end
  private_class_method :current_phase
end
