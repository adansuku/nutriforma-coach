# frozen_string_literal: true

# Initial questionnaire data. Basis for all personalization.
# See docs/02-datos/esquema-bd.md → PROFILE.
class Profile < ApplicationRecord
  include SportReference

  belongs_to :user
  has_many :injuries, dependent: :destroy
  has_many :goals, dependent: :destroy

  GOALS      = %w[lose_fat strength performance health rehab].freeze
  LEVELS     = %w[beginner intermediate advanced].freeze
  EQUIPMENTS = %w[home gym].freeze
  # NUTRI-022. Closed catalog so Rules::RecipeFilter can match reliably —
  # see context/decisions (mobile still sends free text until its own
  # ticket migrates to a closed selector, same pattern as
  # injury-area-closed-selector.md).
  DIET_PREFS = %w[vegetarian vegan gluten_free lactose_free].freeze
  ALLERGIES  = %w[huevo lactosa frutos_secos marisco gluten].freeze
  FOOD_AVERSIONS_MAX_LENGTH = 1000 # provisional (NUTRI-041)
  SECONDARY_GOAL_MAX_LENGTH = 120 # docs/05-reglas/validacion-experto.md §4 (NUTRI-042)

  validates :goal, inclusion: { in: GOALS }, allow_nil: true
  validates :level, inclusion: { in: LEVELS }, allow_nil: true
  validates :equipment, inclusion: { in: EQUIPMENTS }, allow_nil: true
  validates :user_id, uniqueness: true
  validates :food_aversions, length: { maximum: FOOD_AVERSIONS_MAX_LENGTH }
  before_validation :normalize_food_aversions
  validates :secondary_goal, length: { maximum: SECONDARY_GOAL_MAX_LENGTH }
  before_validation :normalize_secondary_goal
  # Only when the value changes: a row still holding legacy free text must
  # not block unrelated updates (e.g. weight) until mobile sends the
  # closed values.
  validate :diet_prefs_must_be_known, if: :will_save_change_to_diet_prefs?
  validate :allergies_must_be_known, if: :will_save_change_to_allergies?
  validate :meal_times_must_be_valid, if: :will_save_change_to_meal_times?

  # Full meal schedule (NUTRI-023): Meal::DEFAULT_TIMES with this profile's
  # overrides on top, always the 4 meal types.
  def resolved_meal_times
    Meal::DEFAULT_TIMES.merge(meal_times.is_a?(Hash) ? meal_times.slice(*Meal::TYPES) : {})
  end

  # Partial update of the overrides: merges into the stored ones (sending
  # one meal keeps the others); a nil value drops that override, back to
  # the default.
  def merge_meal_times(overrides)
    self.meal_times = meal_times.merge(overrides.to_h.transform_keys(&:to_s)).compact
  end

  private

  # Strip whitespace; blank becomes nil so "no aversions" has one representation.
  def normalize_food_aversions
    self.food_aversions = food_aversions.to_s.strip.presence if food_aversions_changed?
  end

  # Same normalization as food_aversions: blank becomes nil.
  def normalize_secondary_goal
    self.secondary_goal = secondary_goal.to_s.strip.presence if secondary_goal_changed?
  end

  def diet_prefs_must_be_known
    unknown = Array(diet_prefs) - DIET_PREFS
    errors.add(:diet_prefs, :inclusion, value: unknown.join(", ")) if unknown.any?
  end

  def meal_times_must_be_valid
    return errors.add(:meal_times, :invalid) unless meal_times.is_a?(Hash)

    unknown = meal_times.keys - Meal::TYPES
    return errors.add(:meal_times, :unknown_values, value: unknown.join(", ")) if unknown.any?

    invalid = meal_times.reject { |_type, time| time.is_a?(String) && Meal::TIME_FORMAT.match?(time) }
    errors.add(:meal_times, :invalid_time, value: invalid.values.join(", ")) if invalid.any?
  end

  def allergies_must_be_known
    unknown = Array(allergies) - ALLERGIES
    errors.add(:allergies, :inclusion, value: unknown.join(", ")) if unknown.any?
  end
end
