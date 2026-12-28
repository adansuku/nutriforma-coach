# frozen_string_literal: true

# Recurring jobs (NUTRI-059), registered when a Sidekiq server boots.
SIDEKIQ_CRON_SCHEDULE = {
  "coach_daily_digest" => { "class" => "CoachDailyDigestJob", "cron" => "0 8 * * * Europe/Madrid",
                            "queue" => "default", "active_job" => true },
  "client_inactivity" => { "class" => "ClientInactivityJob", "cron" => "30 7 * * * Europe/Madrid",
                           "queue" => "default", "active_job" => true },
  # NUTRI-055: fail AI generations (text, and image ones since NUTRI-057)
  # whose worker died, so no card polls forever.
  "ai_generation_sweep" => { "class" => "AiGenerationSweepJob", "cron" => "*/10 * * * *",
                             "queue" => "default", "active_job" => true },
  # NUTRI-039: delete expired plan PDFs and fail the exports nobody finished.
  "plan_export_sweep" => { "class" => "PlanExportSweepJob", "cron" => "0 4 * * * Europe/Madrid",
                           "queue" => "default", "active_job" => true }
}.freeze

Sidekiq.configure_server do |config|
  config.on(:startup) { Sidekiq::Cron::Job.load_from_hash!(SIDEKIQ_CRON_SCHEDULE) }
end
