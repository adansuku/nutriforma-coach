# frozen_string_literal: true

FactoryBot.define do
  factory :ai_generation do
    organization
    kind { "recipe" }
    count { 5 }
    brief { { "goal" => "recuperación", "diet" => [], "excluded_allergens" => [] } }
    status { "queued" }
    model { "claude-haiku-5-5" }

    trait :exercise do
      kind { "exercise" }
      brief { { "sport" => "strength", "level" => "beginner", "equipment" => "gym" } }
    end

    # Staff generation of global content.
    trait :global do
      organization { nil }
      admin
    end
  end
end
