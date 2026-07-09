# frozen_string_literal: true

# A meal within a nutrition plan, linked to a recipe.
# See docs/02-datos/esquema-bd.md → MEAL.
class Meal < ApplicationRecord
  # `type` is a domain column (breakfast/lunch/dinner/snack), not Rails STI.
  self.inheritance_column = nil

  belongs_to :nutrition_plan
  belongs_to :recipe

  TYPES = %w[breakfast lunch dinner snack].freeze

  validates :type, inclusion: { in: TYPES }, allow_nil: true
end
