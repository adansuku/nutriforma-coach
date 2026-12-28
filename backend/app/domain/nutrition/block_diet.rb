# frozen_string_literal: true

module Nutrition
  # Diet tags and allergens of a nutrition block (NUTRI-047), derived from
  # its recipes. Pure Ruby: a recipe responds to `tags` and `allergens` (the
  # shape Rules::RecipeFilter reads).
  #
  #   diet_tags → each of `prefs` that every recipe satisfies, with the same
  #               rule as the plan generator (Rules::RecipeFilter: a vegan
  #               recipe satisfies vegetarian); no recipes → [].
  #   allergens → sorted union of the recipes' allergens.
  #
  # NUTRI-048 warns with Rules::RecipeFilter when applying a block to a
  # client whose diet or allergies it doesn't fit.
  module BlockDiet
    module_function

    def diet_tags(recipes, prefs:)
      return [] if recipes.empty?

      prefs.select do |pref|
        filter = Rules::RecipeFilter.new(diet_prefs: [ pref ])
        recipes.all? { |recipe| filter.eligible?(recipe) }
      end
    end

    def allergens(recipes)
      recipes.flat_map { |recipe| Array(recipe.allergens) }.compact.uniq.sort
    end
  end
end
