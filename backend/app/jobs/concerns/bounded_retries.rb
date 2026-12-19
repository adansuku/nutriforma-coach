# frozen_string_literal: true

# Retries for jobs that are safe to run again (NUTRI-039): 5 attempts with a
# growing wait (about 3 s, 18 s, 1.5 min and 4.5 min), then the error is logged
# and reported to Sentry once and the job ends. Active Job swallows the last
# error, so Sidekiq doesn't start its own 25 retries over it.
#
# A record that no longer exists (a deleted account) ends the job quietly.
# Jobs may override `on_retries_exhausted(error)`.
module BoundedRetries
  extend ActiveSupport::Concern

  ATTEMPTS = 5

  included do
    retry_on StandardError, wait: :polynomially_longer, attempts: ATTEMPTS do |job, error|
      job.send(:give_up, error)
    end
    # Declared last, so it is checked first.
    discard_on ActiveRecord::RecordNotFound
  end

  private

  def give_up(error)
    Rails.logger.error("[#{self.class.name}] job=#{job_id} gave up after #{ATTEMPTS} attempts: #{error.class}: #{error.message}")
    Sentry.capture_exception(error, tags: { job: self.class.name }, extra: { job_id: job_id, arguments: arguments })
    on_retries_exhausted(error)
  end

  def on_retries_exhausted(_error); end
end
