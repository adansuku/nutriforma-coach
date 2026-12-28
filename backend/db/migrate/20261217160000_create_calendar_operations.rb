# frozen_string_literal: true

# NUTRI-048: log of the calendar operations a coach runs on a client's plans
# (apply a block, copy, move, reapply, engine draft). The payload holds the
# ids the operation created and a full snapshot of the rows it removed, so
# undo can restore them with their original ids. Additive: one new table.
#
# Foreign keys:
#   - organization and client restrict (the log lives with them);
#   - performed_by, block and reapplied_from are nulled when the row they
#     point to is deleted: the operation stays in the log.
class CreateCalendarOperations < ActiveRecord::Migration[8.0]
  def change
    create_table :calendar_operations, id: :uuid do |t|
      t.references :organization, null: false, type: :uuid, index: true, foreign_key: true
      t.references :client, null: false, type: :uuid, index: false, foreign_key: { to_table: :users }
      t.references :performed_by, type: :uuid, index: true, foreign_key: { to_table: :users, on_delete: :nullify }
      t.string :kind, null: false
      t.references :block, type: :uuid, index: true, foreign_key: { on_delete: :nullify }
      t.references :reapplied_from, type: :uuid, index: true,
                                    foreign_key: { to_table: :calendar_operations, on_delete: :nullify }
      t.string :mode
      t.date :starts_on
      t.date :ends_on
      t.jsonb :payload, null: false, default: {}
      t.datetime :undone_at

      t.timestamps
    end

    add_index :calendar_operations, %i[client_id created_at]
  end
end
