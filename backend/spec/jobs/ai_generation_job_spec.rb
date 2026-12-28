# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiGenerationJob do
  it "runs the generation on the default queue" do
    generation = create(:ai_generation, :exercise, count: 1)

    expect { described_class.perform_later(generation.id) }.to have_enqueued_job.on_queue("default")
    perform_enqueued_jobs

    expect(generation.reload.status).to eq("succeeded")
  end

  # Test-engineer audit (NUTRI-055): a duplicate delivery spends and saves nothing more.
  it "is idempotent: running it twice calls the AI and saves the drafts once" do
    generation = create(:ai_generation, :exercise, count: 2)

    2.times { described_class.perform_now(generation.id) }

    expect(generation.reload).to have_attributes(status: "succeeded")
    expect(generation.item_ids.size).to eq(2)
    expect(Exercise.count).to eq(2)
    expect(AiUsage.where(ai_generation: generation).count).to eq(1)
  end

  it "ignores a generation that no longer exists" do
    expect { described_class.perform_now(SecureRandom.uuid) }.not_to raise_error
  end
end
