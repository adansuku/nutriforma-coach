FactoryBot.define do
  factory :coach_client do
    organization
    coach factory: %i[user coach]
    invited_by { coach }

    trait :with_email do
      sequence(:email) { |n| "client#{n}@test.com" }
    end

    trait :expired do
      expires_at { 1.minute.ago }
    end

    trait :active do
      status { "active" }
      client factory: :user
      accepted_at { 1.day.ago }
    end

    trait :archived do
      status { "archived" }
      archived_at { 1.hour.ago }
    end
  end

  factory :coach_client_assistant do
    coach_client
    assistant factory: %i[user coach]
  end
end
