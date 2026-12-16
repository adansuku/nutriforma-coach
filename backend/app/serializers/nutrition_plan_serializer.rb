# frozen_string_literal: true

# Serializer for a nutrition plan (docs/03-api → /nutrition-plans).
# completions: { entity_id => Completion } of the plan, loaded in one query.
class NutritionPlanSerializer
  def self.list(plan)
    { id: plan.id, starts_on: plan.starts_on, week: plan.week, target_kcal: plan.target_kcal }
  end

  def self.detail(plan, completions: Completion.for_plan(plan).by_entity)
    list(plan).merge(
      protein: plan.protein, carbs: plan.carbs, fat: plan.fat,
      meals: plan.meals.map do |m|
        { id: m.id, day: m.day, type: m.type, recipe: RecipeSerializer.list(m.recipe),
          **CompletionSerializer.state(completions, m.id) }
      end,
      intake_by_day: DayIntakeQuery.new(plan, completions: completions).all
    )
  end
end
