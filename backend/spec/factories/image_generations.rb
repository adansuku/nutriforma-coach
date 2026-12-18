# frozen_string_literal: true

FactoryBot.define do
  factory :image_generation do
    image_style
    organization { image_style.organization }
    # Persisted even with build: `sample_id` is required.
    sample { association :recipe, strategy: :create }
    provider { "fake" }
    model { "fake-v1" }
    prompt { "Bright food photography.\nSubject: Recipe." }
    aspect_ratio { "16:9" }
    seed { 42 }
    status { "queued" }
    estimated_cost_usd { 0 }
  end
end
