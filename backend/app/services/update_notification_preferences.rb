# frozen_string_literal: true

# Upserts a user's notification preferences (NUTRI-059). `entries` is a list
# of { kind, channel, enabled }; one invalid entry (unknown kind or channel,
# non-boolean enabled) raises ActiveRecord::RecordInvalid (→ 422) and nothing
# is written.
class UpdateNotificationPreferences
  def initialize(user, entries)
    @user = user
    @entries = entries
  end

  def call
    ActiveRecord::Base.transaction do
      @entries.each { |entry| upsert(entry) }
    end
  end

  private

  def upsert(entry)
    preference = @user.notification_preferences.find_or_initialize_by(kind: entry[:kind].to_s,
                                                                      channel: entry[:channel].to_s)
    # Only a real boolean: Active Record would cast "maybe" to true.
    preference.errors.add(:enabled, :inclusion) unless [ true, false ].include?(entry[:enabled])
    raise ActiveRecord::RecordInvalid, preference if preference.errors.any?

    preference.enabled = entry[:enabled]
    preference.save!
  rescue ActiveRecord::RecordNotUnique
    # A concurrent request stored the same row first: update that one.
    retry
  end
end
