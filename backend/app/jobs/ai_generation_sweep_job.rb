# frozen_string_literal: true

# Fails the AI generations that never finished (NUTRI-055): queued or running
# for longer than AiGeneration::STALE_AFTER means their worker died or never
# picked them up. They become failed with `timed_out`, so the card stops
# polling and the coach can try again. Conditional on the status, so a
# generation that finishes meanwhile is left alone (and a late AiGenerationJob
# no longer claims a failed one). Scheduled by config/initializers/sidekiq_cron.rb.
class AiGenerationSweepJob < ApplicationJob
  queue_as :default

  def perform(now = Time.current)
    AiGeneration.stale(now).update_all(status: "failed", error_code: "timed_out", finished_at: now, updated_at: now)
  end
end
