# frozen_string_literal: true

# One coach <-> client conversation per coach link (NUTRI-060). Read state is
# one timestamp per side: everything older than the stamp is read.
class CreateConversations < ActiveRecord::Migration[8.0]
  def change
    create_table :conversations, id: :uuid do |t|
      t.references :coach_client, null: false, foreign_key: { on_delete: :cascade }, type: :uuid, index: { unique: true }
      t.datetime :last_message_at
      t.datetime :coach_read_at
      t.datetime :client_read_at

      t.timestamps
    end
  end
end
