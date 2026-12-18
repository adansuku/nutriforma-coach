# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiGenerationJob do
  it "runs the generation on the default queue" do
    generation = create(:ai_generation, :exercise, count: 1)

    expect { described_class.perform_later(generation.id) }.to have_enqueued_job.on_queue("default")
    perform_enqueued_jobs

    expect(generation.reload.status).to eq("succeeded")
  end

  it "ignores a generation that no longer exists" do
    expect { described_class.perform_now(SecureRandom.uuid) }.not_to raise_error
  end
end
