# frozen_string_literal: true

# Serializer for a nutrition plan (docs/03-api → /nutrition-plans).
class NutritionPlanSerializer
  def self.list(plan)
    { id: plan.id, starts_on: plan.starts_on, week: plan.week, target_kcal: plan.target_kcal }
  end

  def self.detail(plan)
    list(plan).merge(
      protein: plan.protein, carbs: plan.carbs, fat: plan.fat,
      meals: plan.meals.map do |m|
        { id: m.id, day: m.day, type: m.type, recipe: RecipeSerializer.list(m.recipe) }
      end
    )
  end
end
