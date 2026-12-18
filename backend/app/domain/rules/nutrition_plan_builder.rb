# frozen_string_literal: true

module Rules
  # Builds a weekly nutrition plan skeleton: for each day, picks recipes for
  # each meal slot that roughly hit the calorie target, respecting the athlete's
  # dietary tags. Pure Ruby — receives candidate recipes as plain data, returns
  # a plan structure. The service layer persists it. See motor-reglas.md §2.
  #
  # A `recipe` candidate responds to: id, kcal, tags (array). The caller is
  # responsible for pre-filtering candidates (e.g. by diet/allergies,
  # NUTRI-022) — this builder is blind to *why* a slot has no eligible
  # candidate, it just records that it couldn't fill one rather than
  # serving something it wasn't given to choose from.
  PlannedMeal = Data.define(:day, :type, :recipe_id)
  UnfilledMeal = Data.define(:day, :type)
  NutritionPlanDraft = Data.define(:target_kcal, :protein_g, :carbs_g, :fat_g, :meals, :unfilled_meals)

  class NutritionPlanBuilder
    MEAL_SLOTS = %w[breakfast lunch dinner snack].freeze
    # Rough share of daily calories per slot.
    SLOT_SHARE = { "breakfast" => 0.25, "lunch" => 0.35, "dinner" => 0.30, "snack" => 0.10 }.freeze
    DAYS = (1..7).freeze
    # NUTRI-027 (provisional default): kcal-equivalent cost of serving a recipe
    # again in the same week. Big enough that a slightly-off-target but unused
    # recipe wins over repeating the closest one, small enough that the slot's
    # calorie target still decides among similarly fitting recipes.
    REPEAT_PENALTY_KCAL = 80

    def initialize(macro_targets, recipes, config: Config.default)
      @targets = macro_targets
      @recipes = recipes
      @config = config
      @uses = Hash.new(0)
    end

    def call
      planned, unfilled = DAYS.flat_map { |day| meals_for_day(day) }.partition { |m| m.is_a?(PlannedMeal) }
      NutritionPlanDraft.new(
        target_kcal: @targets.kcal,
        protein_g: @targets.protein_g,
        carbs_g: @targets.carbs_g,
        fat_g: @targets.fat_g,
        meals: planned,
        unfilled_meals: unfilled
      )
    end

    private

    def meals_for_day(day)
      MEAL_SLOTS.map do |slot|
        target = @targets.kcal * SLOT_SHARE[slot]
        recipe = pick_recipe(slot, target)
        next UnfilledMeal.new(day:, type: slot) if recipe.nil?

        @uses[recipe.id] += 1
        PlannedMeal.new(day:, type: slot, recipe_id: recipe.id)
      end
    end

    # Recipes that fit the slot: tagged with it, or with no meal-slot tag at
    # all (those fit any slot, like Library::RecipesQuery `meal_type`). When a
    # strict diet leaves none, any eligible recipe beats an empty slot.
    def fitting(slot)
      matches = @recipes.select do |r|
        meal_tags = Array(r.tags) & MEAL_SLOTS
        meal_tags.empty? || meal_tags.include?(slot)
      end
      matches.empty? ? @recipes : matches
    end

    # Recipe whose kcal is closest to the slot target, penalised for each time
    # it was already served this week so the week has variety. Ties keep the
    # catalog order, so the result is deterministic.
    def pick_recipe(slot, target_kcal)
      fitting(slot).min_by.with_index do |r, i|
        [ (r.kcal.to_i - target_kcal).abs + (REPEAT_PENALTY_KCAL * @uses[r.id]), i ]
      end
    end
  end
end
