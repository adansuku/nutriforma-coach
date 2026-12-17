# frozen_string_literal: true

# An exercise prescribed in a training session block (NUTRI-046). The
# generic prescription columns are valid for any sport; `metrics` holds the
# sport-specific ones (`{ "rpe" => 8 }`), whose keys must be metrics of the
# block's sport (no sport → the whole Sport::METRICS vocabulary). Values are
# non-negative numbers, except `pace` and `heart_rate_zone`, which also take a short text
# ("4:30/km", "Z2"). See docs/02-datos/esquema-bd.md → BLOCK_EXERCISE.
class BlockExercise < ApplicationRecord
  TEXT_METRICS = %w[pace heart_rate_zone].freeze
  MAX_TEXT_METRIC_LENGTH = 20
  COUNT_COLUMNS = %i[sets duration_seconds distance_m rest_seconds rounds].freeze
  # Largest value of an `integer` column: anything above it would fail on
  # insert (ActiveModel::RangeError → 500) instead of being a 422.
  MAX_INTEGER = 2_147_483_647

  belongs_to :block, inverse_of: :block_exercises
  belongs_to :exercise

  normalizes :metrics, with: ->(metrics) { metrics.is_a?(Hash) ? metrics.deep_stringify_keys : metrics }

  validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates(*COUNT_COLUMNS, numericality: { only_integer: true, greater_than_or_equal_to: 0,
                                            less_than_or_equal_to: MAX_INTEGER }, allow_nil: true)
  validates :reps, length: { maximum: 30 }
  validates :intensity, length: { maximum: 60 }
  validates :notes, length: { maximum: 1000 }
  validate :block_must_be_a_session
  validate :metrics_must_fit_sport

  private

  def block_must_be_a_session
    errors.add(:block, :not_a_session) if block && !block.session?
  end

  def metrics_must_fit_sport
    return errors.add(:metrics, :invalid) unless metrics.is_a?(Hash)

    unknown = metrics.keys - Sport.metrics_for(block&.sport)
    return errors.add(:metrics, :unknown_values, value: unknown.join(", ")) if unknown.any?

    invalid = metrics.reject { |key, value| valid_metric_value?(key, value) }
    errors.add(:metrics, :invalid_values, value: invalid.keys.join(", ")) if invalid.any?
  end

  def valid_metric_value?(key, value)
    return value.finite? && !value.negative? if value.is_a?(Numeric)

    TEXT_METRICS.include?(key) && value.is_a?(String) && value.strip.present? &&
      value.length <= MAX_TEXT_METRIC_LENGTH
  end
end
