# frozen_string_literal: true

# NUTRI-043: member invitations (coach/assistant). The token is the secret
# the invitee uses to join; the row is kept after acceptance or revocation
# as an audit trail.
class CreateInvitations < ActiveRecord::Migration[8.0]
  def change
    create_table :invitations, id: :uuid do |t|
      t.references :organization, null: false, foreign_key: true, type: :uuid, index: false
      t.references :invited_by, null: false, foreign_key: { to_table: :users }, type: :uuid
      t.string :email, null: false
      t.string :role, null: false
      t.string :token, null: false
      t.datetime :expires_at, null: false
      t.datetime :accepted_at
      t.references :accepted_by, foreign_key: { to_table: :users }, type: :uuid
      t.datetime :revoked_at

      t.timestamps
    end

    add_index :invitations, :token, unique: true
    add_index :invitations, %i[organization_id email]
  end
end
