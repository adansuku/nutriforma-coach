# frozen_string_literal: true

# NUTRI-039: one PDF export of a client's plan asked for from the coach
# panel. Additive: a new table. The file lives in Active Storage and is
# deleted with the row (PlanExportSweepJob, after `expires_at`).
#
# Foreign keys:
#   - coach_client cascade: access to the file goes through the link;
#   - requested_by nullify: null too when staff ask for it in support mode.
class CreatePlanExports < ActiveRecord::Migration[8.1]
  def change
    create_table :plan_exports, id: :uuid do |t|
      t.references :coach_client, type: :uuid, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.references :requested_by, type: :uuid, index: true, foreign_key: { to_table: :users, on_delete: :nullify }
      t.date :starts_on, null: false
      t.date :ends_on, null: false
      t.string :content, null: false, default: "all"
      t.string :status, null: false, default: "queued"
      t.string :error_code
      t.datetime :finished_at
      t.datetime :expires_at, null: false

      t.timestamps
    end

    add_index :plan_exports, %i[coach_client_id created_at]
    add_index :plan_exports, :expires_at
    add_check_constraint :plan_exports, "status IN ('queued', 'running', 'succeeded', 'failed')",
                         name: "plan_exports_status_check"
    add_check_constraint :plan_exports, "content IN ('all', 'training', 'nutrition')", name: "plan_exports_content_check"
    add_check_constraint :plan_exports, "ends_on >= starts_on", name: "plan_exports_range_check"
  end
end
