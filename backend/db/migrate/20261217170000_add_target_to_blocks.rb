# frozen_string_literal: true

# NUTRI-052: the nutrition target of a meal, nutrition day or nutrition week
# block ({ kcal, protein, carbs, fat }, each optional). Additive and
# nullable: existing blocks have no target. Validated by Block
# (Nutrition::BlockTarget).
class AddTargetToBlocks < ActiveRecord::Migration[8.0]
  def change
    add_column :blocks, :target, :jsonb
  end
end
