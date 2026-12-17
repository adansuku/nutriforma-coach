# frozen_string_literal: true

# NUTRI-023: per-user meal schedule. Stores only the overrides
# ({ "dinner" => "20:30" }); Profile#resolved_meal_times fills the rest from
# Meal::DEFAULT_TIMES. Additive and reversible.
class AddMealTimesToProfiles < ActiveRecord::Migration[8.0]
  def change
    add_column :profiles, :meal_times, :jsonb, default: {}, null: false
  end
end
