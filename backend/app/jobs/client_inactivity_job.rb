# frozen_string_literal: true

# Tells each coach about clients with no activity (a completed item, a session
# feedback or a check-in) for INACTIVE_AFTER days (NUTRI-059). One
# `client_inactive` notice per inactivity episode: the dedupe key carries the
# date of the client's last activity, so the notice does not repeat daily.
# Scheduled daily by config/initializers/sidekiq_cron.rb.
class ClientInactivityJob < ApplicationJob
  queue_as :default

  INACTIVE_AFTER = 5.days

  def perform(now = Time.current)
    CoachClient.active.where.not(client_id: nil).includes(:client).find_each do |link|
      last = last_activity(link)
      next if last > now - INACTIVE_AFTER

      Notify.call(user: link.coach, kind: "client_inactive", dedupe_key: "client_inactive:#{link.client_id}:#{last.to_date}",
                  payload: { client_id: link.client_id, client_name: link.client.name.presence || link.client.email,
                             days: (now.to_date - last.to_date).to_i })
    end
  end

  private

  # The newest sign of life; the link's own start when there is none yet.
  def last_activity(link)
    client_id = link.client_id
    [ Completion.where(user_id: client_id).maximum(:created_at),
      SessionFeedback.where(user_id: client_id).maximum(:created_at),
      Checkin.where(user_id: client_id).maximum(:created_at),
      link.accepted_at || link.updated_at ].compact.max
  end
end
