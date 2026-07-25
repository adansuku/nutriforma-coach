# frozen_string_literal: true

# Base food catalog with macros per 100 g. `SOURCES` supports USDA/BEDCA/OFF
# imports, but the current seed (lib/tasks/catalog.rake) is hand-curated
# (source: "own"). See docs/02-datos/esquema-bd.md → FOOD.
class Food < ApplicationRecord
  include Catalogable

  SOURCES = %w[usda bedca off own].freeze

  has_many :recipe_foods, dependent: :restrict_with_error
  has_many :recipes, through: :recipe_foods

  validates :name, presence: true
  validates :source, inclusion: { in: SOURCES }, allow_nil: true
end
