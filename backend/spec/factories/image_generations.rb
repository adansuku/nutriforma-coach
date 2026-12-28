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

    # NUTRI-058: an image of a library item (the sample), not yet run.
    trait :item do
      purpose { "item" }
    end

    # A succeeded item generation waiting for review, with its image attached.
    trait :pending_draft do
      item
      status { "succeeded" }
      review_status { "pending" }
      started_at { 1.minute.ago }
      finished_at { 30.seconds.ago }

      after(:create) do |generation|
        generation.image.attach(io: StringIO.new(Images::FakeProvider.new.generate(
          Images::Request.new(prompt: generation.prompt, model: "fake-v1", aspect_ratio: "16:9", seed: 1)
        ).bytes), filename: "item.png", content_type: "image/png")
      end
    end
  end
end
