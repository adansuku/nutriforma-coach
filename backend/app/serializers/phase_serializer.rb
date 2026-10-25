# frozen_string_literal: true

# Serializer for a goal phase (docs/03-api → /profiles/goals/:goal_id/phases).
class PhaseSerializer
  def self.call(phase)
    {
      id: phase.id,
      goal_id: phase.goal_id,
      phase_type: phase.phase_type,
      starts_on: phase.starts_on,
      ends_on: phase.ends_on,
      volume_multiplier: phase.volume_multiplier,
      intensity_note: phase.intensity_note,
      carb_band: phase.carb_band
    }
  end
end
