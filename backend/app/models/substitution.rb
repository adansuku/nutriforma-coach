# frozen_string_literal: true

# Append-only event each time a user (or the system) substitutes an exercise
# or a meal. Preference signal for the MVP 3 AI.
# See docs/02-datos/esquema-bd.md → SUBSTITUTION.
class Substitution < ApplicationRecord
  # `type` is a domain column (exercise/meal), not Rails STI.
  self.inheritance_column = nil

  belongs_to :user

  TYPES   = %w[exercise meal].freeze
  REASONS = %w[disliked no_equipment injury missing_ingredients no_time other].freeze
  SOURCES = %w[user system].freeze

  validates :type, inclusion: { in: TYPES }
  validates :reason, inclusion: { in: REASONS }, allow_nil: true
  validates :source, inclusion: { in: SOURCES }, allow_nil: true
end
