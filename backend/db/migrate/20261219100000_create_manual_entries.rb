# frozen_string_literal: true

# Internal team manual, read and edited in the staff backoffice (NUTRI-040).
class CreateManualEntries < ActiveRecord::Migration[8.1]
  def change
    create_table :manual_entries, id: :uuid do |t|
      t.string :key
      t.string :title, null: false
      t.string :category, null: false
      t.integer :position, null: false, default: 0
      t.text :body, null: false
      t.timestamps
    end

    add_index :manual_entries, :key, unique: true
    add_index :manual_entries, %i[category position]
  end
end
