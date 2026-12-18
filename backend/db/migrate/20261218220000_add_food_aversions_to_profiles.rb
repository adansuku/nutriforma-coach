# frozen_string_literal: true

# Free-text food aversions the athlete declares (NUTRI-041). Nullable and
# additive; the closed diet_prefs/allergies columns are untouched.
class AddFoodAversionsToProfiles < ActiveRecord::Migration[8.1]
  def change
    add_column :profiles, :food_aversions, :text
  end
end
