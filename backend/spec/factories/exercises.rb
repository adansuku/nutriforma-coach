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
  end
end
