# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiGenerationSweepJob do
  let(:now) { Time.zone.parse("2026-12-18 12:00") }

  def generation(status:, age:)
    create(:ai_generation, status: status, created_at: now - age)
  end

  it "fails queued and running generations older than STALE_AFTER with timed_out" do
    queued = generation(status: "queued", age: 31.minutes)
    running = generation(status: "running", age: 2.hours)

    described_class.perform_now(now)

    [ queued, running ].each do |stale|
      expect(stale.reload).to have_attributes(status: "failed", error_code: "timed_out", finished_at: now)
    end
  end

  it "leaves recent and finished generations untouched" do
    recent = generation(status: "running", age: 5.minutes)
    done = generation(status: "succeeded", age: 2.hours)

    described_class.perform_now(now)

    expect(recent.reload.status).to eq("running")
    expect(done.reload).to have_attributes(status: "succeeded", error_code: nil)
  end

  it "is never claimed again by a late AiGenerationJob" do
    stale = generation(status: "queued", age: 1.hour)
    described_class.perform_now(now)

    expect(Ai::RunGeneration.call(stale.reload).status).to eq("failed")
    expect(AiUsage.count).to eq(0)
  end

  # NUTRI-057: image generations (previews) are swept the same way.
  it "fails stale image generations with timed_out and leaves the others alone" do
    stale = create(:image_generation, status: "running", created_at: now - 31.minutes)
    recent = create(:image_generation, status: "queued", created_at: now - 5.minutes)
    done = create(:image_generation, status: "succeeded", created_at: now - 2.hours)

    described_class.perform_now(now)

    expect(stale.reload).to have_attributes(status: "failed", error_code: "timed_out", finished_at: now)
    expect(recent.reload.status).to eq("queued")
    expect(done.reload).to have_attributes(status: "succeeded", error_code: nil)
    expect(Images::RunPreview.call(stale).status).to eq("failed")
  end
end
