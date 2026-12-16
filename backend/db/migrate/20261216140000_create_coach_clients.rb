# frozen_string_literal: true

# NUTRI-044: the coach <-> client link. The row is also the client
# invitation (status `invited`, `client_id` null) until someone accepts the
# code; then it becomes `active`, and later `archived`. A client has at most
# one active coach (partial unique index).
class CreateCoachClients < ActiveRecord::Migration[8.0]
  def change
    create_table :coach_clients, id: :uuid do |t|
      t.references :organization, null: false, foreign_key: true, type: :uuid, index: false
      t.references :coach, null: false, foreign_key: { to_table: :users }, type: :uuid
      t.references :client, foreign_key: { to_table: :users }, type: :uuid, index: false
      t.references :invited_by, foreign_key: { to_table: :users }, type: :uuid
      t.string :status, null: false, default: "invited"
      t.string :email
      t.string :code, null: false
      t.datetime :expires_at, null: false
      t.datetime :accepted_at
      t.datetime :archived_at
      t.boolean :engine_plans, null: false, default: false

      t.timestamps
    end

    add_index :coach_clients, :code, unique: true
    add_index :coach_clients, %i[organization_id coach_id]
    add_index :coach_clients, :client_id
    add_index :coach_clients, :email
    add_index :coach_clients, :client_id, unique: true, where: "status = 'active'",
                                          name: "index_coach_clients_one_active_per_client"
  end
end
