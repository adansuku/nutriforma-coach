FactoryBot.define do
  factory :recipe do
    sequence(:name) { |n| "Recipe #{n}" }
    base_servings { 1 }
    kcal { 400 }
    protein { 25 }
    carbs { 40 }
    fat { 12 }
    fiber_g { 8 }
    tags { [ "prebiotic" ] }
    status { "published" }

    trait :draft do
      status { "draft" }
    end
  end
end
