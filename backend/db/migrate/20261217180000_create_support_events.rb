# frozen_string_literal: true

# NUTRI-075: audit log of the staff's support mode in a coach organization's
# panel (enter, exit and every write). Additive: one new table, never
# updated, so only created_at.
#
# Foreign keys:
#   - organization cascades: the log goes with the organization;
#   - admin restricts: the audit trail keeps who did it.
class CreateSupportEvents < ActiveRecord::Migration[8.0]
  def change
    create_table :support_events, id: :uuid do |t|
      t.references :admin, null: false, type: :uuid, index: true, foreign_key: true
      t.references :organization, null: false, type: :uuid, index: false, foreign_key: { on_delete: :cascade }
      t.string :action, null: false
      t.string :resource_type
      t.uuid :resource_id
      t.string :detail
      t.datetime :created_at, null: false
    end

    add_index :support_events, %i[organization_id created_at]
    add_check_constraint :support_events, "action IN ('enter', 'exit', 'create', 'update', 'destroy')",
                         name: "support_events_action_check"
  end
end
