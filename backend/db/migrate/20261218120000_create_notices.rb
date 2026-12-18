# frozen_string_literal: true

# In-app notices of the athlete (NUTRI-029). Only kind + payload are stored;
# the texts live in the client. `dedupe_key` makes the creation idempotent.
class CreateNotices < ActiveRecord::Migration[8.0]
  def change
    create_table :notices, id: :uuid do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }, type: :uuid, index: false
      t.string :kind, null: false
      t.jsonb :payload, null: false, default: {}
      t.string :dedupe_key
      t.datetime :read_at

      t.timestamps
    end

    add_index :notices, %i[user_id dedupe_key], unique: true
    add_index :notices, %i[user_id read_at]
  end
end
