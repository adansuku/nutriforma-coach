# frozen_string_literal: true

# NUTRI-043: a user's role (owner/coach/assistant) inside an organization.
# One membership per user and organization.
class CreateMemberships < ActiveRecord::Migration[8.0]
  def change
    create_table :memberships, id: :uuid do |t|
      t.references :organization, null: false, foreign_key: true, type: :uuid, index: false
      t.references :user, null: false, foreign_key: true, type: :uuid
      t.string :role, null: false

      t.timestamps
    end

    add_index :memberships, %i[organization_id user_id], unique: true
  end
end
