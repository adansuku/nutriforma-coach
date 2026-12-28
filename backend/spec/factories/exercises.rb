FactoryBot.define do
  factory :exercise do
    sequence(:name) { |n| "Exercise #{n}" }
    type { "strength" }
    muscle_group { "legs" }
    equipment { "gym" }
    sport { "strength" }
    level { "intermediate" }
    status { "published" }

    trait :draft do
      status { "draft" }
    end

    # NUTRI-045: private library item of an organization (global by default).
    # Pass `organization:` to pick which one.
    trait :private_item do
      organization
    end
  end
end
