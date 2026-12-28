# frozen_string_literal: true

# NUTRI-045: per-user favorites over library items (Exercise, Recipe, Food).
# Polymorphic item without FK; catalog models delete their favorites.
class CreateLibraryFavorites < ActiveRecord::Migration[8.0]
  def change
    create_table :library_favorites, id: :uuid do |t|
      t.references :user, null: false, type: :uuid, index: false,
                          foreign_key: { on_delete: :cascade }
      t.string :item_type, null: false
      t.uuid :item_id, null: false

      t.timestamps
    end

    add_index :library_favorites, %i[user_id item_type item_id], unique: true,
                                                                 name: "index_library_favorites_uniqueness"
    add_index :library_favorites, %i[item_type item_id]
  end
end
