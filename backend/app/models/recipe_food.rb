# frozen_string_literal: true

# Join between a recipe and a food, with the ingredient quantity.
# See docs/02-datos/esquema-bd.md → RECIPE_FOOD.
class RecipeFood < ApplicationRecord
  belongs_to :recipe
  belongs_to :food

  validates :quantity_g, numericality: { greater_than: 0 }, allow_nil: true
  validate :food_within_recipe_library

  private

  # NUTRI-045: a recipe may use global foods or foods of its own
  # organization; a global recipe only global foods. Never another
  # organization's private food.
  def food_within_recipe_library
    return if food.nil? || recipe.nil?
    return if food.organization_id.nil? || food.organization_id == recipe.organization_id

    errors.add(:food, :outside_library)
  end
end
