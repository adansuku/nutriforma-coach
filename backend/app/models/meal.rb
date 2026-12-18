# frozen_string_literal: true

# A meal within a nutrition plan, linked to a recipe.
# NUTRI-048: a coach's meal may carry its own `time` ("HH:MM", else the
# owner's schedule applies), `notes` and an order within the day
# (`position`); `calendar_operation` is the operation that wrote it (undo).
# See docs/02-datos/esquema-bd.md → MEAL.
class Meal < ApplicationRecord
  include PlanOrigin

  # `type` is a domain column (breakfast/lunch/dinner/snack), not Rails STI.
  self.inheritance_column = nil

  belongs_to :nutrition_plan
  belongs_to :recipe
  belongs_to :calendar_operation, optional: true

  TYPES = %w[breakfast lunch dinner snack].freeze

  # PROVISIONAL (NUTRI-023) — default meal schedule, Spanish timetable
  # (the design shows "Desayuno · 8:00", "Cena · 21:00"). Pending validation
  # by the domain expert. A profile stores only its overrides
  # (Profile#meal_times); Profile#resolved_meal_times merges them on top.
  DEFAULT_TIMES = {
    "breakfast" => "08:00", "lunch" => "14:00", "snack" => "17:30", "dinner" => "21:00"
  }.freeze

  # "HH:MM", 00:00-23:59.
  TIME_FORMAT = /\A([01]\d|2[0-3]):[0-5]\d\z/

  normalizes :time, with: ->(value) { value.to_s.strip.presence }

  validates :allow_substitutions, inclusion: { in: [ true, false ] }
  validates :type, inclusion: { in: TYPES }, allow_nil: true
  validates :time, format: { with: TIME_FORMAT }, allow_nil: true
  validates :notes, length: { maximum: 1000 }
  validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
end
