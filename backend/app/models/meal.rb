# frozen_string_literal: true

# A meal within a nutrition plan, linked to a recipe.
# See docs/02-datos/esquema-bd.md → MEAL.
class Meal < ApplicationRecord
  # `type` is a domain column (breakfast/lunch/dinner/snack), not Rails STI.
  self.inheritance_column = nil

  belongs_to :nutrition_plan
  belongs_to :recipe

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

  validates :type, inclusion: { in: TYPES }, allow_nil: true
end
