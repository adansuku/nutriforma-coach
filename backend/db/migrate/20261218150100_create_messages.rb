# frozen_string_literal: true

# Messages of a conversation (NUTRI-060), optionally anchored to a session or
# a meal of the client's plans (the anchor is nulled if the item is deleted).
class CreateMessages < ActiveRecord::Migration[8.0]
  def change
    create_table :messages, id: :uuid do |t|
      t.references :conversation, null: false, foreign_key: { on_delete: :cascade }, type: :uuid, index: false
      t.references :sender, null: false, foreign_key: { to_table: :users, on_delete: :cascade }, type: :uuid
      t.text :body, null: false
      t.string :image_url
      t.references :session, foreign_key: { on_delete: :nullify }, type: :uuid
      t.references :meal, foreign_key: { on_delete: :nullify }, type: :uuid

      t.datetime :created_at, null: false
    end

    add_index :messages, %i[conversation_id created_at]
  end
end
