# frozen_string_literal: true

# GET/PUT /v1/notification_preferences (NUTRI-059): every kind the user can
# receive, defaults resolved. Athlete kinds for everyone, plus the coach's
# when the user is a coach or an organization member.
class NotificationPreferencesSerializer
  def self.kinds_for(user)
    kinds = NotificationCatalog.athlete_kinds
    kinds += NotificationCatalog.coach_kinds if user.coach_notifications?
    kinds.uniq
  end

  def self.call(user)
    kinds = kinds_for(user)
    resolved = NotificationPreference.resolve(user, kinds)
    { preferences: kinds.map { |kind| { kind: kind, channels: resolved.fetch(kind) } } }
  end
end
