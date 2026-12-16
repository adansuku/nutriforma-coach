# frozen_string_literal: true

# Exercise catalog (library). The generator reads from published records.
# See docs/02-datos/esquema-bd.md → EXERCISE.
class Exercise < ApplicationRecord
  include Catalogable
  include CatalogImage
  include SportReference

  # `type` is a domain column (strength/cardio/mobility/technique), not Rails STI.
  self.inheritance_column = nil

  TYPES  = %w[strength cardio mobility technique].freeze
  LEVELS = %w[beginner intermediate advanced].freeze

  validates :name, presence: true
  validates :type, inclusion: { in: TYPES }, allow_nil: true
  validates :level, inclusion: { in: LEVELS }, allow_nil: true
  validate :metrics_must_fit_sport, if: -> { will_save_change_to_metrics? || will_save_change_to_sport? }

  private

  # How the exercise is prescribed must make sense for its sport (boxing →
  # rounds, not watts). No sport, or an unknown one (already reported on
  # `sport`), falls back to the whole closed vocabulary.
  def metrics_must_fit_sport
    unknown = Array(metrics) - allowed_metrics
    errors.add(:metrics, :unknown_values, value: unknown.join(", ")) if unknown.any?
  end

  def allowed_metrics
    return Sport::METRICS if sport.blank?

    Sport.find_by(key: sport)&.metrics || Sport::METRICS
  end
end
