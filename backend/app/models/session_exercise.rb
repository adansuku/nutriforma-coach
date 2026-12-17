# frozen_string_literal: true

# Prescription of an exercise within a session (N-N join).
# NUTRI-048: it carries the same generic prescription columns as a block
# exercise (duration, distance, rounds, intensity, notes) and its sport
# `metrics`, so a block is copied into a plan without losing anything.
# See docs/02-datos/esquema-bd.md → SESSION_EXERCISE.
class SessionExercise < ApplicationRecord
  COUNT_COLUMNS = %i[duration_seconds distance_m rounds].freeze

  belongs_to :session
  belongs_to :exercise

  normalizes :metrics, with: ->(metrics) { metrics.is_a?(Hash) ? metrics.deep_stringify_keys : metrics }

  validates(*COUNT_COLUMNS, numericality: { only_integer: true, greater_than_or_equal_to: 0,
                                            less_than_or_equal_to: BlockExercise::MAX_INTEGER }, allow_nil: true)
  validates :intensity, length: { maximum: 60 }
  validates :notes, length: { maximum: 1000 }
  validate :metrics_must_be_a_hash

  private

  def metrics_must_be_a_hash
    errors.add(:metrics, :invalid) unless metrics.is_a?(Hash)
  end
end
