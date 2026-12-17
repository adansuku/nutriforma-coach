# frozen_string_literal: true

# NUTRI-047: the recipes of a nutrition block (`meal` or `nutrition_day`).
# Additive: one new table, nothing else changes.
#
# Foreign keys:
#   - block_id cascades: the rows go away with their block;
#   - recipe_id restricts: a recipe used by a block can't be deleted
#     (Library::DestroyItem → 422 `in_use`).
class CreateBlockRecipes < ActiveRecord::Migration[8.0]
  def change
    create_table :block_recipes, id: :uuid do |t|
      t.references :block, null: false, type: :uuid, index: false, foreign_key: { on_delete: :cascade }
      t.references :recipe, null: false, type: :uuid, index: true, foreign_key: true
      t.integer :position, null: false, default: 0
      t.float :servings, null: false, default: 1.0
      t.string :meal_type
      t.string :time
      t.text :notes

      t.timestamps
    end

    add_index :block_recipes, %i[block_id position]
  end
end
