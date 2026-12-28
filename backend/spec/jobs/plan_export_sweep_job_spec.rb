# frozen_string_literal: true

require "rails_helper"

RSpec.describe PlanExportSweepJob do
  it "deletes the expired exports with their files" do
    expired = create(:plan_export, :ready, expires_at: 1.minute.ago)
    kept = create(:plan_export, :ready)
    blob = expired.file.blob

    perform_enqueued_jobs { described_class.perform_later }

    expect(PlanExport.all).to contain_exactly(kept)
    expect(ActiveStorage::Blob.exists?(blob.id)).to be(false)
    expect(blob.service.exist?(blob.key)).to be(false)
    expect(kept.reload).to be_downloadable
  end

  it "fails the ones nobody finished and leaves the rest" do
    now = Time.zone.parse("2026-12-18 12:00")
    queued, running = %w[queued running].map { |status| create(:plan_export, status: status, created_at: now - 2.hours, expires_at: now + 1.day) }
    recent = create(:plan_export, created_at: now - 10.minutes, expires_at: now + 1.day)

    described_class.perform_now(now)

    expect([ queued, running ].map(&:reload)).to all(have_attributes(status: "failed", error_code: "timed_out", finished_at: now))
    expect(recent.reload.status).to eq("queued")
  end

  it "runs every day" do
    expect(SIDEKIQ_CRON_SCHEDULE.values.pluck("class")).to include(described_class.name)
  end
end
