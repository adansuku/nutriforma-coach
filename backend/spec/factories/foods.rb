FactoryBot.define do
  factory :food do
    sequence(:name) { |n| "Food #{n}" }
    source { "usda" }
    kcal_100g { 100 }
    protein_100g { 5 }
    carbs_100g { 15 }
    fat_100g { 2 }
    fiber_100g { 3 }
    status { "published" }
  end
end
