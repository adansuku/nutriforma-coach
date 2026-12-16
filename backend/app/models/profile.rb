# frozen_string_literal: true

# Initial questionnaire data. Basis for all personalization.
# See docs/02-datos/esquema-bd.md → PROFILE.
class Profile < ApplicationRecord
  belongs_to :user
  has_many :injuries, dependent: :destroy
  has_many :goals, dependent: :destroy

  GOALS      = %w[lose_fat strength performance health rehab].freeze
  SPORTS     = %w[trail road strength].freeze
  LEVELS     = %w[beginner intermediate advanced].freeze
  EQUIPMENTS = %w[home gym].freeze
  # NUTRI-022. Closed catalog so Rules::RecipeFilter can match reliably —
  # see context/decisions (mobile still sends free text until its own
  # ticket migrates to a closed selector, same pattern as
  # injury-area-closed-selector.md).
  DIET_PREFS = %w[vegetarian vegan gluten_free lactose_free].freeze
  ALLERGIES  = %w[huevo lactosa frutos_secos marisco gluten].freeze

  validates :goal, inclusion: { in: GOALS }, allow_nil: true
  validates :sport, inclusion: { in: SPORTS }, allow_nil: true
  validates :level, inclusion: { in: LEVELS }, allow_nil: true
  validates :equipment, inclusion: { in: EQUIPMENTS }, allow_nil: true
  validates :user_id, uniqueness: true
  # Only when the value changes: a row still holding legacy free text must
  # not block unrelated updates (e.g. weight) until mobile sends the
  # closed values.
  validate :diet_prefs_must_be_known, if: :will_save_change_to_diet_prefs?
  validate :allergies_must_be_known, if: :will_save_change_to_allergies?

  private

  def diet_prefs_must_be_known
    unknown = Array(diet_prefs) - DIET_PREFS
    errors.add(:diet_prefs, :inclusion, value: unknown.join(", ")) if unknown.any?
  end

  def allergies_must_be_known
    unknown = Array(allergies) - ALLERGIES
    errors.add(:allergies, :inclusion, value: unknown.join(", ")) if unknown.any?
  end
end
