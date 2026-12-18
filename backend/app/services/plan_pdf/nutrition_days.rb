# frozen_string_literal: true

module PlanPdf
  # The diet part of each printed day (NUTRI-039): the meals by time, their
  # ingredients for the servings prescribed, and the day's totals against the
  # targets of the nutrition plan covering it.
  #
  # A recipe's `quantity_g` is for its `base_servings` (as
  # Nutrition::RecipeMacros computes its macros), so a meal needs
  # quantity_g / base_servings × servings. A recipe with one of the client's
  # allergens is not printed at all: only which allergen it has.
  class NutritionDays
    LATEST_TIME = "99:99"
    MACROS = %i[kcal protein carbs fat].freeze

    def initialize(items)
      @items = items
      @allergies = Array(items.client.profile&.allergies)
      @times = items.client.profile&.resolved_meal_times || Meal::DEFAULT_TIMES
    end

    def on(date)
      records = sorted(by_date.fetch(date, []))
      meals = records.map { |record| meal(record) }
      Content::NutritionDay.new(meals: meals, totals: totals(meals.reject(&:excluded)),
                                target: target(@items.nutrition_plans.on(date)))
    end

    private

    def by_date
      @by_date ||= preloaded_meals.group_by { |meal| meal.read_attribute("on_date") }
    end

    def preloaded_meals
      @items.meals.tap do |records|
        ActiveRecord::Associations::Preloader.new(records: records, associations: { recipe: { recipe_foods: :food } }).call
      end
    end

    def sorted(records)
      records.sort_by.with_index { |meal, index| [ time_of(meal) || LATEST_TIME, meal.position, index ] }
    end

    def time_of(meal)
      meal.time || @times[meal.type]
    end

    def meal(record)
      allergens = record.recipe.recipe_foods.flat_map { |row| Array(row.food.allergens) }.uniq & @allergies
      return excluded_meal(record, allergens) if allergens.any?

      Content::Meal.new(type: record.type, time: time_of(record), recipe: record.recipe.name, servings: record.servings || 1.0,
                        ingredients: ingredients(record), macros: macros(record), notes: record.notes.presence, excluded: nil)
    end

    def excluded_meal(record, allergens)
      labels = allergens.map { |value| I18n.t("backoffice.panel.common.values.allergy.#{value}", default: value) }
      Content::Meal.new(type: record.type, time: time_of(record), recipe: nil, servings: nil, ingredients: [], macros: nil,
                        notes: nil, excluded: labels)
    end

    # The main ingredient first; the ones without a quantity last.
    def ingredients(record)
      factor = (record.servings || 1.0) / record.recipe.base_servings
      record.recipe.recipe_foods.sort_by { |row| [ -row.quantity_g.to_f, row.food.name ] }.map do |row|
        Content::Ingredient.new(food_id: row.food_id, name: row.food.name, grams: row.quantity_g && (row.quantity_g * factor),
                                note: row.note.presence)
      end
    end

    def macros(record)
      Content::Macros.new(**DayIntakeQuery.meal_macros(record), complete: !record.recipe.kcal.nil?)
    end

    def totals(meals)
      return if meals.empty?

      sums = MACROS.index_with { |key| meals.sum { |meal| meal.macros.public_send(key) } }
      Content::Macros.new(**sums, complete: meals.all? { |meal| meal.macros.complete })
    end

    def target(plan)
      return if plan&.target_kcal.nil?

      Content::Macros.new(kcal: plan.target_kcal, protein: plan.protein, carbs: plan.carbs, fat: plan.fat, complete: true)
    end
  end
end
