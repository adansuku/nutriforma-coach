FactoryBot.define do
  factory :membership do
    organization
    user factory: %i[user coach]
    role { "coach" }

    trait :owner do
      role { "owner" }
    end

    trait :assistant do
      role { "assistant" }
    end
  end
end
