# frozen_string_literal: true

# Serializer for a nutrition plan (docs/03-api → /nutrition-plans).
# completions: { entity_id => Completion } of the plan, loaded in one query.
# Calendar fields (NUTRI-023): ends_on, today_day, period, days, and each
# meal's date + time ("HH:MM": the meal's own time, NUTRI-048, else the
# owner's meal schedule). Meals are ordered by day, then time, then their
# position. NUTRI-048: origin and source_block_id of the plan; origin,
# notes and servings of each meal. NUTRI-054: each meal's kcal (recipe ×
# servings) and allow_substitutions.
class NutritionPlanSerializer
  # Day-less / type-less rows sort last.
  LAST = 99
  LATEST_TIME = "99:99"

  def self.list(plan)
    { id: plan.id, starts_on: plan.starts_on, ends_on: PlanCalendarSerializer.ends_on(plan),
      week: plan.week, target_kcal: plan.target_kcal, origin: plan.origin, source_block_id: plan.source_block_id }
  end

  def self.detail(plan, completions: Completion.for_plan(plan).by_entity)
    calendar = PlanCalendarSerializer.calendar(plan)
    times = meal_times(plan)
    list(plan)
      .merge(protein: plan.protein, carbs: plan.carbs, fat: plan.fat)
      .merge(PlanCalendarSerializer.detail(calendar))
      .merge(
        meals: ordered_meals(plan, times).map { |m| meal(m, calendar, times, completions) },
        intake_by_day: DayIntakeQuery.new(plan, completions: completions).all
      )
  end

  # The plan owner's schedule; defaults when the profile is missing.
  def self.meal_times(plan)
    plan.user&.profile&.resolved_meal_times || Meal::DEFAULT_TIMES
  end

  # By day, then time, position; type and id keep the order stable on a tie.
  def self.ordered_meals(plan, times)
    plan.meals.includes(:recipe).sort_by do |m|
      [ m.day || LAST, time_of(m, times) || LATEST_TIME, m.position, Meal::TYPES.index(m.type) || LAST, m.id ]
    end
  end

  def self.time_of(meal, times)
    meal.time || times[meal.type]
  end

  def self.meal(meal, calendar, times, completions)
    { id: meal.id, day: meal.day, date: PlanCalendarSerializer.date(calendar, meal.day),
      time: time_of(meal, times), type: meal.type, servings: meal.servings, notes: meal.notes, origin: meal.origin,
      allow_substitutions: meal.allow_substitutions, kcal: kcal(meal),
      recipe: RecipeSerializer.list(meal.recipe),
      **CompletionSerializer.state(completions, meal.id) }
  end
  # nil when the recipe has no kcal (nil servings count as 1).
  def self.kcal(meal)
    meal.recipe.kcal && DayIntakeQuery.meal_macros(meal)[:kcal].round
  end
  private_class_method :meal_times, :ordered_meals, :time_of, :meal, :kcal
end
