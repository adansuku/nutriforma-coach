FactoryBot.define do
  factory :recipe_food do
    recipe
    food
    quantity_g { 100 }
  end
end
