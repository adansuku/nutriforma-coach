FactoryBot.define do
  factory :nutrition_plan do
    user
    starts_on { Date.new(2026, 1, 5) }
    week { 1 }
    target_kcal { 2340 }
    protein { 168 }
    carbs { 250 }
    fat { 65 }
  end
end
