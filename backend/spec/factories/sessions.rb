FactoryBot.define do
  factory :session do
    training_plan
    day { 1 }
    type { "strength" }
    duration_minutes { 45 }
  end
end
