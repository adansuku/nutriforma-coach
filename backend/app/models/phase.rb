# frozen_string_literal: true

# Macrocycle phase (base/build/peak/taper) of a date-bound Goal. Structure
# only — NUTRI-013 owns the engine that assigns phases and fills their
# parameters. See docs/02-datos/esquema-bd.md → PHASE.
class Phase < ApplicationRecord
  belongs_to :goal
  # The plan outlives its phase (the FK has no ON DELETE action).
  has_many :training_plans, dependent: :nullify

  PHASE_TYPES = %w[base build peak taper].freeze

  validates :phase_type, inclusion: { in: PHASE_TYPES }, allow_nil: true
end
