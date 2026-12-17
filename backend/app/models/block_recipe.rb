# frozen_string_literal: true

# A recipe of a nutrition block (NUTRI-047): a `meal` or a `nutrition_day`.
# `servings` multiplies the recipe's per-serving macros; `meal_type` groups
# the rows of a day into meals (required there, optional in a meal block);
# `time` is "HH:MM". Totals are computed on read (Nutrition::BlockTotals),
# never stored. See docs/02-datos/esquema-bd.md → BLOCK_RECIPE.
class BlockRecipe < ApplicationRecord
  MAX_SERVINGS = 50

  belongs_to :block, inverse_of: :block_recipes
  belongs_to :recipe

  normalizes :meal_type, :time, with: ->(value) { value.to_s.strip.presence }

  validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :servings, numericality: { greater_than: 0, less_than_or_equal_to: MAX_SERVINGS }
  validates :meal_type, inclusion: { in: Meal::TYPES }, allow_nil: true
  validates :time, format: { with: Meal::TIME_FORMAT }, allow_nil: true
  validates :notes, length: { maximum: 1000 }
  validate :block_must_hold_recipes
  validate :meal_type_required_in_day

  private

  def block_must_hold_recipes
    errors.add(:block, :not_nutrition) if block && !block.recipe_leaf?
  end

  def meal_type_required_in_day
    errors.add(:meal_type, :required_in_day) if block&.kind == "nutrition_day" && meal_type.nil?
  end
end
