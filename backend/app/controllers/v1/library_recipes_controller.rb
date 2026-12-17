# frozen_string_literal: true

module V1
  # An organization's library of recipes (NUTRI-045). `foods` replaces the
  # ingredients; the macros are always computed from them (client values
  # are not accepted). Flow in LibraryItemsController; contract in
  # docs/03-api → Library.
  class LibraryRecipesController < LibraryItemsController
    PERMITTED = [ :name, :base_servings, :instructions, :image_url, :image_credit, :status, { tags: [] } ].freeze
    FILTERS = [ :tags, :exclude_allergens, :meal_type,
                *::Library::RecipesQuery::MACROS.flat_map { |macro| [ :"#{macro}_min", :"#{macro}_max" ] } ].freeze
    # Accept flat bodies (the controller name doesn't match a model).
    wrap_parameters :item, include: %i[name base_servings instructions tags image_url image_credit status foods]

    private

    def model
      Recipe
    end

    def query_class
      ::Library::RecipesQuery
    end

    def detail_scope
      Recipe.includes(recipe_foods: :food)
    end

    # nil when the body has no `foods` key (ingredients kept); otherwise the
    # list as plain hashes. Anything malformed (null, a scalar, an entry that
    # isn't an object) stays non-Hash, so Library::ReplaceIngredients
    # rejects it (422) instead of keeping or clearing the ingredients.
    def ingredients
      return unless wrapped_body.key?(:foods)

      foods = wrapped_body[:foods]
      return [ foods ] unless foods.is_a?(Array)

      foods.map { |row| row.is_a?(ActionController::Parameters) ? row.permit(:food_id, :quantity_g, :note).to_h : row }
    end
  end
end
