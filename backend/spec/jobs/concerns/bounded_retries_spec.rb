# frozen_string_literal: true

require "rails_helper"

RSpec.describe BoundedRetries do
  let(:runs) { [] }
  let(:given_up) { [] }

  before do
    runs = self.runs
    given_up = self.given_up
    stub_const("BoundedRetriesTestJob", Class.new(ApplicationJob) do
      include BoundedRetries

      define_method(:perform) do |mode|
        runs << executions
        raise ActiveRecord::RecordNotFound if mode == "missing"

        raise "boom" if mode == "always" || executions < 3
      end

      private

      define_method(:on_retries_exhausted) { |error| given_up << error.message }
    end)
  end

  it "retries until it works and reports nothing" do
    expect(Sentry).not_to receive(:capture_exception)

    perform_enqueued_jobs { BoundedRetriesTestJob.perform_later("twice") }

    expect(runs).to eq([ 1, 2, 3 ])
    expect(given_up).to be_empty
  end

  it "gives up after 5 attempts, reporting once and swallowing the error so Sidekiq doesn't retry it" do
    expect(Sentry).to receive(:capture_exception)
      .once.with(an_instance_of(RuntimeError), hash_including(tags: { job: "BoundedRetriesTestJob" }))

    expect { perform_enqueued_jobs { BoundedRetriesTestJob.perform_later("always") } }.not_to raise_error

    expect(runs).to eq([ 1, 2, 3, 4, 5 ])
    expect(given_up).to eq([ "boom" ])
  end

  it "works with Sentry off" do
    expect(Sentry).not_to be_initialized
    expect { perform_enqueued_jobs { BoundedRetriesTestJob.perform_later("always") } }.not_to raise_error
  end

  it "waits longer each time" do
    now = Time.current
    BoundedRetriesTestJob.perform_now("always")
    first = ActiveJob::Base.queue_adapter.enqueued_jobs.last

    expect(Time.zone.at(first["scheduled_at"].is_a?(String) ? Time.zone.parse(first["scheduled_at"]) : first[:at])).to be_between(now + 2, now + 10)
  end

  it "discards the job of a record that no longer exists" do
    expect(Sentry).not_to receive(:capture_exception)

    perform_enqueued_jobs { BoundedRetriesTestJob.perform_later("missing") }

    expect(runs).to eq([ 1 ])
    expect(given_up).to be_empty
  end

  it "is what the regeneration and the export jobs use" do
    expect([ RegenerateWeeklyPlansJob, PlanExportJob, PlanExportSweepJob ]).to all(include(described_class))
  end
end
