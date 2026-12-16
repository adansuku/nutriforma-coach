# frozen_string_literal: true

# NUTRI-044: assistants assigned to a client (they see only these clients).
class CreateCoachClientAssistants < ActiveRecord::Migration[8.0]
  def change
    create_table :coach_client_assistants, id: :uuid do |t|
      t.references :coach_client, null: false, foreign_key: true, type: :uuid, index: false
      t.references :assistant, null: false, foreign_key: { to_table: :users }, type: :uuid

      t.timestamps
    end

    add_index :coach_client_assistants, %i[coach_client_id assistant_id], unique: true
  end
end
