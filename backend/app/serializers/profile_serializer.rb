# frozen_string_literal: true

# Serializer for a profile matching the API contract (docs/03-api → /profiles).
class ProfileSerializer
  FIELDS = %i[
    id user_id age sex weight height body_fat_pct goal sport level
    days_per_week session_minutes equipment diet_prefs allergies food_aversions secondary_goal
  ].freeze

  # meal_times: the full schedule (defaults + the profile's overrides).
  def self.call(profile)
    FIELDS.index_with { |field| profile.public_send(field) }
          .merge(meal_times: profile.resolved_meal_times)
  end
end
