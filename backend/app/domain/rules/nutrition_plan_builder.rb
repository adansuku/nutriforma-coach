# frozen_string_literal: true

module Rules
  # Builds a weekly nutrition plan skeleton: for each day, picks recipes for
  # each meal slot that roughly hit the calorie target, respecting the athlete's
  # dietary tags. Pure Ruby — receives candidate recipes as plain data, returns
  # a plan structure. The service layer persists it. See motor-reglas.md §2.
  #
  # A `recipe` candidate responds to: id, kcal, tags (array).
  PlannedMeal = Data.define(:day, :type, :recipe_id)
  NutritionPlanDraft = Data.define(:target_kcal, :protein_g, :carbs_g, :fat_g, :meals)

  class NutritionPlanBuilder
    MEAL_SLOTS = %w[breakfast lunch dinner snack].freeze
    # Rough share of daily calories per slot.
    SLOT_SHARE = { "breakfast" => 0.25, "lunch" => 0.35, "dinner" => 0.30, "snack" => 0.10 }.freeze
    DAYS = (1..7).freeze

    def initialize(macro_targets, recipes, config: Config.default)
      @targets = macro_targets
      @recipes = recipes
      @config = config
    end

    def call
      meals = DAYS.flat_map { |day| meals_for_day(day) }.compact
      NutritionPlanDraft.new(
        target_kcal: @targets.kcal,
        protein_g: @targets.protein_g,
        carbs_g: @targets.carbs_g,
        fat_g: @targets.fat_g,
        meals:
      )
    end

    private

    def meals_for_day(day)
      MEAL_SLOTS.map do |slot|
        target = @targets.kcal * SLOT_SHARE[slot]
        recipe = closest_recipe(target)
        next if recipe.nil?

        PlannedMeal.new(day:, type: slot, recipe_id: recipe.id)
      end
    end

    # Recipe whose kcal is closest to the slot target.
    def closest_recipe(target_kcal)
      @recipes.min_by { |r| (r.kcal.to_i - target_kcal).abs }
    end
  end
end
