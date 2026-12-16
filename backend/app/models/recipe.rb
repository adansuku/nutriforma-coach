# frozen_string_literal: true

# Recipe catalog. Composed of foods (RecipeFood). The MVP 1 generator works at
# recipe level using cached macros. See docs/02-datos/esquema-bd.md → RECIPE.
class Recipe < ApplicationRecord
  include Catalogable
  include CatalogImage

  has_many :recipe_foods, dependent: :destroy
  has_many :foods, through: :recipe_foods

  validates :name, presence: true
  validates :base_servings, numericality: { greater_than: 0 }

  # NUTRI-022: the union of this recipe's ingredient foods' allergens, as a
  # virtual `allergens` attribute — one round trip, no N+1. Shared by
  # GenerateNutritionPlan and RecipesController so the aggregate SQL lives
  # in a single place. Used by Rules::RecipeFilter.
  scope :with_allergens, lambda {
    select("recipes.*, array(SELECT DISTINCT unnest(foods.allergens) " \
           "FROM foods INNER JOIN recipe_foods ON recipe_foods.food_id = foods.id " \
           "WHERE recipe_foods.recipe_id = recipes.id) AS allergens")
  }
end
