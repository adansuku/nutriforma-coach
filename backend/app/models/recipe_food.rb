# frozen_string_literal: true

# Join between a recipe and a food, with the ingredient quantity.
# See docs/02-datos/esquema-bd.md → RECIPE_FOOD.
class RecipeFood < ApplicationRecord
  belongs_to :recipe
  belongs_to :food

  validates :quantity_g, numericality: { greater_than: 0 }, allow_nil: true
end
