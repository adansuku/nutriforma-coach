# frozen_string_literal: true

# Recipe catalog. Composed of foods (RecipeFood). The MVP 1 generator works at
# recipe level using cached macros. See docs/02-datos/esquema-bd.md → RECIPE.
class Recipe < ApplicationRecord
  include Catalogable
  include CatalogImage

  # Nutrition blocks using this recipe (NUTRI-047) prevent its deletion
  # (Library::DestroyItem → 422 `in_use`); the FK restricts it too.
  # Declared first so the check runs before anything else is destroyed.
  has_many :block_recipes, dependent: :restrict_with_error
  has_many :recipe_foods, dependent: :destroy
  has_many :foods, through: :recipe_foods

  # Meal-slot tags (NUTRI-052): the franjas a recipe fits. A recipe with none
  # of them fits any slot (Library::RecipesQuery `meal_type`).
  MEAL_TAGS = Meal::TYPES
  # Known tag vocabulary (diet + meal slot + microbiota), labelled in the
  # backoffice under `backoffice.values.recipe_tag`. Provisional and not
  # validated: `tags` stays free text, so a tag outside this list is kept and
  # shown as typed.
  TAGS = [ *%w[vegetarian vegan gluten_free lactose_free], *MEAL_TAGS,
           *%w[fermented prebiotic high_fiber plant_diversity polyphenols] ].freeze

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
