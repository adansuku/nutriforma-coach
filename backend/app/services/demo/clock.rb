# frozen_string_literal: true

require "active_support/testing/time_helpers"

module Demo
  # Lets the seed write history: rows created while `at(time)` is active get
  # that time as created_at, so the services run exactly as they would have
  # on those past days. Always call `reset` (or use `travelling`) afterwards.
  class Clock
    include ActiveSupport::Testing::TimeHelpers

    def at(time)
      travel_to(time)
    end

    def reset
      travel_back
    end

    # No emails or pushes leave the seed: jobs enqueued by the services
    # (Notify mails, regeneration) go to a throwaway test adapter.
    def self.without_jobs
      previous = ActiveJob::Base.queue_adapter
      ActiveJob::Base.queue_adapter = ActiveJob::QueueAdapters::TestAdapter.new
      yield
    ensure
      ActiveJob::Base.queue_adapter = previous
    end
  end
end
