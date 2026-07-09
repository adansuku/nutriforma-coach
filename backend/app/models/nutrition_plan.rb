# frozen_string_literal: true

# Weekly nutrition plan with calorie/macro targets.
# See docs/02-datos/esquema-bd.md → NUTRITION_PLAN.
class NutritionPlan < ApplicationRecord
  belongs_to :user
  has_many :meals, -> { order(:day) }, dependent: :destroy, inverse_of: :nutrition_plan
end
