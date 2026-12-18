# frozen_string_literal: true

# Serializer for a recipe (docs/03-api → /recipes).
# The list view omits ingredients; the detail view includes them.
class RecipeSerializer
  LIST_FIELDS = %i[id name kcal protein carbs fat tags image_url].freeze

  def self.list(recipe)
    LIST_FIELDS.index_with { |field| recipe.public_send(field) }
  end

  def self.detail(recipe)
    list(recipe).merge(
      base_servings: recipe.base_servings,
      instructions: recipe.instructions,
      fiber_g: recipe.fiber_g,
      image_url: recipe.image_url,
      foods: recipe.recipe_foods.map do |rf|
        { food: FoodSerializer.call(rf.food), quantity_g: rf.quantity_g, note: rf.note }
      end
    )
  end
end
