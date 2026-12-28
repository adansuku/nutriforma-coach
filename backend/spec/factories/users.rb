FactoryBot.define do
  factory :user do
    sequence(:email) { |n| "user#{n}@test.com" }
    password { "password123" }
    name { "Test User" }

    trait :coach do
      role { "coach" }
    end
  end
end
