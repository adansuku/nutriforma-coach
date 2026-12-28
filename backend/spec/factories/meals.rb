FactoryBot.define do
  factory :meal do
    nutrition_plan
    recipe
    day { 1 }
    type { "lunch" }
    servings { 1.0 }
  end
end
