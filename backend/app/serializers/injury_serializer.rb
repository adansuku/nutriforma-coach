# frozen_string_literal: true

# Serializer for an injury (docs/03-api → /profiles/injuries).
class InjurySerializer
  def self.call(injury)
    { id: injury.id, profile_id: injury.profile_id, area: injury.area, note: injury.note }
  end
end
