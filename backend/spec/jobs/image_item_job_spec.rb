# frozen_string_literal: true

require "rails_helper"

RSpec.describe ImageItemJob do
  let(:style) { create(:image_style) }
  let(:generation) { create(:image_generation, :item, image_style: style) }

  it "runs the generation into a pending draft" do
    described_class.perform_now(generation.id)

    expect(generation.reload).to have_attributes(status: "succeeded", review_status: "pending")
  end

  it "does nothing when the generation is gone" do
    expect { described_class.perform_now(SecureRandom.uuid) }.not_to raise_error
  end

  it "enqueues itself after the wait when the provider failed transiently, then gives up as failed" do
    provider = instance_double(Images::FalProvider)
    allow(provider).to receive(:generate).and_raise(Images::ProviderError, "boom")
    allow(Images::Provider).to receive(:build).and_return(provider)
    allow(Images::Provider).to receive(:choice).and_call_original
    generation.update!(provider: "fal", model: "fal-ai/flux-lora")
    allow(Images::Provider).to receive(:choice).with("fal", env: ENV)
                                               .and_return(instance_double(Images::Provider::Choice, used: "fal"))

    expect { described_class.perform_now(generation.id) }
      .to have_enqueued_job(described_class).with(generation.id)
    expect(enqueued_jobs.last[:at]).to be_within(5).of(30.seconds.from_now.to_f)
    expect(generation.reload).to have_attributes(status: "queued", attempts: 1)

    2.times { described_class.perform_now(generation.id) }

    expect(generation.reload).to have_attributes(status: "failed", error_code: "provider_error", attempts: 2)
  end

  it "is swept as timed_out when it never finishes" do
    stale = create(:image_generation, :item, image_style: style, created_at: 2.hours.ago)

    AiGenerationSweepJob.perform_now

    expect(stale.reload).to have_attributes(status: "failed", error_code: "timed_out")
  end
end
