# frozen_string_literal: true

FactoryBot.define do
  factory :image_style do
    organization
    sequence(:name) { |n| "Image style #{n}" }
    item_kind { "recipe" }
    provider { "fal" }
    model { "fal-ai/flux-lora" }
    base_prompt { "Bright editorial food photography, natural light, white plate." }
    negative_prompt { "text, watermark" }
    aspect_ratio { "16:9" }
    active { false }

    trait :exercise do
      item_kind { "exercise" }
      base_prompt { "Clean studio photo of an athlete training, soft light." }
    end

    trait :active do
      active { true }
    end

    # Staff style of the global catalog.
    trait :global do
      organization { nil }
    end
  end
end
