# frozen_string_literal: true

# Consumed vs target intake per day of a nutrition plan (NUTRI-024).
# The single place where "X of Y kcal" is computed: used by
# NutritionPlanSerializer.detail (intake_by_day) and by the meal completion
# response (intake).
#
# Consumed = current recipe of each completed meal of this plan × servings
# (follows a substitution). Target = the plan's daily targets.
class DayIntakeQuery
  MACROS = %i[protein carbs fat].freeze

  # Unrounded recipe macros × servings (nil servings count as 1).
  def self.meal_macros(meal)
    recipe = meal.recipe
    servings = meal.servings || 1.0
    { kcal: recipe.kcal.to_f * servings }
      .merge(MACROS.to_h { |m| [ m, recipe.public_send(m).to_f * servings ] })
  end

  # completions: { entity_id => Completion } of this plan (Completion.by_entity)
  def initialize(plan, completions: Completion.for_plan(plan).by_entity)
    @plan = plan
    @completions = completions
  end

  # Every distinct meal day of the plan, sorted; days with nothing marked
  # report zero consumption.
  def all
    meals_by_day.keys.sort.map { |day| for_day(day) }
  end

  def for_day(day)
    done = meals_by_day.fetch(day, []).select { |m| @completions.key?(m.id) }
    { day: day, consumed: consumed(done), target: target }
  end

  private

  def meals_by_day
    @meals_by_day ||= @plan.meals.includes(:recipe).where.not(day: nil).group_by(&:day)
  end

  def consumed(meals)
    totals = meals.map { |m| self.class.meal_macros(m) }
    sum = ->(key) { totals.sum { |t| t[key] } }
    { kcal: sum.call(:kcal).round }.merge(MACROS.to_h { |m| [ m, sum.call(m).to_f.round(1) ] })
  end

  def target
    { kcal: @plan.target_kcal, protein: @plan.protein, carbs: @plan.carbs, fat: @plan.fat }
  end
end
