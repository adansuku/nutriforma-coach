# frozen_string_literal: true

# NUTRI-026: how-to steps of an exercise (one step per line), shown in the
# athlete's exercise detail. Additive and nullable.
class AddInstructionsToExercises < ActiveRecord::Migration[8.1]
  def change
    add_column :exercises, :instructions, :text
  end
end
