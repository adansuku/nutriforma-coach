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
end
