FactoryBot.define do
  factory :training_plan do
    user
    starts_on { Date.new(2026, 1, 5) }
    week { 1 }
    status { "active" }
  end
end
