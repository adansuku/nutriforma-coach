# frozen_string_literal: true

# Recurring jobs (NUTRI-059), registered when a Sidekiq server boots.
SIDEKIQ_CRON_SCHEDULE = {
  "coach_daily_digest" => { "class" => "CoachDailyDigestJob", "cron" => "0 8 * * * Europe/Madrid",
                            "queue" => "default", "active_job" => true },
  "client_inactivity" => { "class" => "ClientInactivityJob", "cron" => "30 7 * * * Europe/Madrid",
                           "queue" => "default", "active_job" => true }
}.freeze

Sidekiq.configure_server do |config|
  config.on(:startup) { Sidekiq::Cron::Job.load_from_hash!(SIDEKIQ_CRON_SCHEDULE) }
end
