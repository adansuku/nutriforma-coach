FactoryBot.define do
  factory :invitation do
    organization
    invited_by factory: %i[user coach]
    sequence(:email) { |n| "invitee#{n}@test.com" }
    role { "assistant" }

    trait :expired do
      expires_at { 1.minute.ago }
    end

    trait :revoked do
      revoked_at { 1.hour.ago }
    end

    trait :accepted do
      accepted_at { 1.hour.ago }
      accepted_by factory: :user
    end
  end
end
