# frozen_string_literal: true

# Exercise catalog (library). The generator reads from published records.
# See docs/02-datos/esquema-bd.md → EXERCISE.
class Exercise < ApplicationRecord
  include Catalogable
  include CatalogImage

  # `type` is a domain column (strength/cardio/mobility), not Rails STI.
  self.inheritance_column = nil

  TYPES  = %w[strength cardio mobility].freeze
  SPORTS = %w[trail road strength general].freeze
  LEVELS = %w[beginner intermediate advanced].freeze

  validates :name, presence: true
  validates :type, inclusion: { in: TYPES }, allow_nil: true
  validates :level, inclusion: { in: LEVELS }, allow_nil: true
end
