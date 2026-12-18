# frozen_string_literal: true

# NUTRI-061: the coach's review of a coached client's check-in. Holds the
# engine's proposal until the coach decides it. Additive: one new table.
#
# The review goes with its check-in and its coach link (account deletion);
# decided_by and calendar_operation are nulled when their row is deleted.
class CreateCheckinReviews < ActiveRecord::Migration[8.0]
  def change
    create_table :checkin_reviews, id: :uuid do |t|
      t.references :checkin, null: false, type: :uuid, index: { unique: true }, foreign_key: { on_delete: :cascade }
      t.references :coach_client, null: false, type: :uuid, index: false, foreign_key: { on_delete: :cascade }
      t.string :status, null: false, default: "proposed"
      t.string :rule
      t.integer :delta_kcal, null: false, default: 0
      t.float :delta_volume, null: false, default: 0.0
      t.text :notes
      t.text :comment
      t.datetime :decided_at
      t.references :decided_by, type: :uuid, foreign_key: { to_table: :users, on_delete: :nullify }
      t.references :calendar_operation, type: :uuid, foreign_key: { on_delete: :nullify }

      t.timestamps
    end

    add_index :checkin_reviews, %i[coach_client_id status]
    add_check_constraint :checkin_reviews, "status IN ('proposed', 'applied', 'modified', 'discarded', 'superseded')",
                         name: "checkin_reviews_status_values"
  end
end
