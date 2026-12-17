# frozen_string_literal: true

# Base food catalog with macros per 100 g. `SOURCES` supports USDA/BEDCA/OFF
# imports, but the current seed (lib/tasks/catalog.rake) is hand-curated
# (source: "own"). See docs/02-datos/esquema-bd.md → FOOD.
class Food < ApplicationRecord
  include Catalogable

  SOURCES = %w[usda bedca off own].freeze
  # Per-100 g columns that feed a recipe's computed macros (NUTRI-045).
  MACRO_COLUMNS = %w[kcal_100g protein_100g carbs_100g fat_100g fiber_100g].freeze

  has_many :recipe_foods, dependent: :restrict_with_error
  has_many :recipes, through: :recipe_foods

  validates :name, presence: true
  validates :source, inclusion: { in: SOURCES }, allow_nil: true
  # NUTRI-045: private foods use the closed allergy values of Profile so the
  # diet/allergy filter recognises them. Global foods keep the backoffice's
  # free-text field until staff get a selector; only checked on change.
  validate :allergens_must_be_known, if: -> { organization_id.present? && will_save_change_to_allergens? }

  # True when the last save changed any per-100 g macro (private recipes
  # using this food must then be recomputed, Library::RecomputeRecipeMacros).
  def saved_change_to_macros?
    MACRO_COLUMNS.any? { |column| saved_change_to_attribute?(column) }
  end

  private

  def allergens_must_be_known
    unknown = Array(allergens) - Profile::ALLERGIES
    errors.add(:allergens, :unknown_values, value: unknown.join(", ")) if unknown.any?
  end
end
