# frozen_string_literal: true

# Free-text secondary goal the athlete declares (NUTRI-042). Nullable and
# additive; the closed `goal` column is untouched.
class AddSecondaryGoalToProfiles < ActiveRecord::Migration[8.1]
  def change
    add_column :profiles, :secondary_goal, :text
  end
end
