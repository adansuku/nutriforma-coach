# frozen_string_literal: true

# Daily email to each coach with the unread coach notices of the last 24 hours
# (NUTRI-059). Only when the coach has the `daily_digest` email preference on
# (default on) and there is something to say. Scheduled at 08:00 by
# config/initializers/sidekiq_cron.rb.
class CoachDailyDigestJob < ApplicationJob
  queue_as :default

  WINDOW = 24.hours
  MAX_NOTICES = 50

  def perform(now = Time.current)
    recent = Notice.unread.where(kind: NotificationCatalog::COACH_KINDS, created_at: (now - WINDOW)..now)
    User.where(id: recent.select(:user_id)).find_each do |user|
      next unless user.coach_notifications?
      next unless NotificationPreference.enabled?(user, NotificationCatalog::DIGEST_KIND, "email")

      notices = recent.where(user_id: user.id).latest.limit(MAX_NOTICES).to_a
      NoticeMailer.with(user: user, notices: notices).daily_digest.deliver_later
    end
  end
end
