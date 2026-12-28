# frozen_string_literal: true

# Exercise catalog (library). The generator reads from published records.
# See docs/02-datos/esquema-bd.md → EXERCISE.
class Exercise < ApplicationRecord
  include Catalogable
  include CatalogImage
  include SportReference

  # Blocks prescribing this exercise (NUTRI-046) prevent its deletion
  # (Library::DestroyItem → 422 `in_use`); the FK restricts it too.
  has_many :block_exercises, dependent: :restrict_with_error

  # `type` is a domain column (strength/cardio/mobility/technique), not Rails STI.
  self.inheritance_column = nil

  TYPES  = %w[strength cardio mobility technique].freeze
  LEVELS = %w[beginner intermediate advanced].freeze
  # Known muscle groups, labelled in the backoffice under
  # `backoffice.values.muscle_group`. Provisional and not validated:
  # `muscle_group` stays free text, so other values are kept as typed.
  MUSCLE_GROUPS = %w[legs chest back shoulders arms core full_body].freeze

  validates :name, presence: true
  validates :type, inclusion: { in: TYPES }, allow_nil: true
  validates :level, inclusion: { in: LEVELS }, allow_nil: true
  validate :metrics_must_fit_sport, if: -> { will_save_change_to_metrics? || will_save_change_to_sport? }

  private

  # How the exercise is prescribed must make sense for its sport (boxing →
  # rounds, not watts). No sport, or an unknown one (already reported on
  # `sport`), falls back to the whole closed vocabulary.
  def metrics_must_fit_sport
    unknown = Array(metrics) - Sport.metrics_for(sport)
    errors.add(:metrics, :unknown_values, value: unknown.join(", ")) if unknown.any?
  end
end
