FactoryBot.define do
  factory :notice do
    user
    kind { "plan_generated" }
    payload { { week: 1 } }
  end
end
