# frozen_string_literal: true

# Daily cleanup of plan exports (NUTRI-039): deletes the expired ones with
# their files and fails the ones whose worker died (unfinished for longer than
# PlanExport::STALE_AFTER). Scheduled by config/initializers/sidekiq_cron.rb.
class PlanExportSweepJob < ApplicationJob
  include BoundedRetries

  queue_as :default

  def perform(now = Time.current)
    # One by one through Rails, so each file is purged too.
    PlanExport.expired(now).find_each(&:destroy!)
    PlanExport.stale(now).update_all(status: "failed", error_code: "timed_out", finished_at: now, updated_at: now)
  end
end
