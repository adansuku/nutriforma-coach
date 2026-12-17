# frozen_string_literal: true

module Library
  # An organization's library of recipes (NUTRI-045), with each recipe's
  # aggregated `allergens` (Recipe.with_allergens, no N+1). Besides the
  # common filters of ItemsQuery:
  #   tags                 - comma list; the recipe has all of them
  #   exclude_allergens    - comma list; drops recipes with any ingredient
  #                          food carrying one of them
  #   kcal|protein|carbs|fat _min/_max - per-serving bounds (inclusive)
  #   meal_type            - breakfast | lunch | dinner | snack (NUTRI-052):
  #                          recipes tagged with it or with no meal tag at all
  #                          (an untagged recipe fits any slot). Like an
  #                          unknown status/origin, an unknown value matches
  #                          nothing.
  class RecipesQuery < ItemsQuery
    MACROS = %i[kcal protein carbs fat].freeze

    # Same join as Recipe.with_allergens, as a condition.
    ALLERGEN_MATCH = "EXISTS (SELECT 1 FROM recipe_foods INNER JOIN foods ON foods.id = recipe_foods.food_id " \
                     "WHERE recipe_foods.recipe_id = recipes.id AND foods.allergens && ARRAY[?]::varchar[])"
    MEAL_TYPE_MATCH = "? = ANY(recipes.tags) OR NOT (COALESCE(recipes.tags, '{}') && ARRAY[?]::varchar[])"

    private

    def model
      Recipe
    end

    def base_relation
      super.with_allergens
    end

    def filter(scope, filters)
      scope = contains_all(scope, :tags, filters[:tags]) if filters[:tags].present?
      scope = exclude_allergens(scope, list(filters[:exclude_allergens]))
      scope = by_meal_type(scope, filters[:meal_type].to_s) if filters[:meal_type].present?
      MACROS.reduce(scope) do |relation, macro|
        in_range(relation, macro, filters[:"#{macro}_min"], filters[:"#{macro}_max"])
      end
    end

    def by_meal_type(scope, meal_type)
      Recipe::MEAL_TAGS.include?(meal_type) ? scope.where(MEAL_TYPE_MATCH, meal_type, Recipe::MEAL_TAGS) : scope.none
    end

    def exclude_allergens(scope, allergens)
      allergens.empty? ? scope : scope.where.not(ALLERGEN_MATCH, allergens)
    end
  end
end
