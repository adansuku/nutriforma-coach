# frozen_string_literal: true

module Library
  # Stores the computed per-serving macros (Nutrition::RecipeMacros) of a
  # private library recipe (NUTRI-045). Global recipes keep their
  # hand-entered macros and are never touched.
  #
  # Call `for_recipe` after saving a private recipe's ingredients, and
  # `for_food` after a food's per-100 g macros change (`Food#saved_change_to_macros?`):
  # every private recipe that uses it is recomputed. Explicit on purpose (no
  # model callback), like every other use case.
  #
  # `store` skips the global guard: only for a global recipe whose macros
  # must come from its ingredients (AI-generated global drafts, NUTRI-055).
  class RecomputeRecipeMacros
    def self.for_recipe(recipe)
      new(recipe).call
    end

    def self.for_food(food)
      Recipe.where.not(organization_id: nil)
            .where(id: RecipeFood.where(food_id: food.id).select(:recipe_id))
            .find_each { |recipe| for_recipe(recipe) }
    end

    def initialize(recipe)
      @recipe = recipe
    end

    # Returns false (and changes nothing) for a global recipe.
    def call
      return false if @recipe.global?

      store
    end

    # Computes and stores the per-serving macros, whoever owns the recipe.
    def store
      macros = Nutrition::RecipeMacros.new(base_servings: @recipe.base_servings, ingredients:).call
      @recipe.update!(macros.to_h)
    end

    private

    # Read from the database (not the in-memory association) so the result
    # always reflects the ingredients just saved.
    def ingredients
      RecipeFood.where(recipe_id: @recipe.id).includes(:food).map do |recipe_food|
        food = recipe_food.food
        Food::MACRO_COLUMNS.to_h { |column| [ column.to_sym, food[column] ] }
                           .merge(quantity_g: recipe_food.quantity_g)
      end
    end
  end
end
