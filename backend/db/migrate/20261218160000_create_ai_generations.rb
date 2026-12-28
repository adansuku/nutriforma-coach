# frozen_string_literal: true

# NUTRI-055: one AI generation request (a brief → N library drafts). Additive:
# a new table. `organization_id` NULL is a staff generation of global content.
#
# Foreign keys:
#   - organization cascades: the history goes with the organization;
#   - user / admin nullify: the generation outlives who asked for it.
class CreateAiGenerations < ActiveRecord::Migration[8.0]
  def change
    create_table :ai_generations, id: :uuid do |t|
      t.references :organization, type: :uuid, index: false, foreign_key: { on_delete: :cascade }
      t.references :user, type: :uuid, index: true, foreign_key: { on_delete: :nullify }
      t.references :admin, type: :uuid, index: true, foreign_key: { on_delete: :nullify }
      t.string :kind, null: false
      t.integer :count, null: false, default: 5
      t.jsonb :brief, null: false, default: {}
      t.string :status, null: false, default: "queued"
      t.string :model
      t.uuid :item_ids, array: true, null: false, default: []
      t.jsonb :rejected, null: false, default: []
      t.string :error_code
      t.datetime :started_at
      t.datetime :finished_at

      t.timestamps
    end

    add_index :ai_generations, %i[organization_id created_at]
    add_check_constraint :ai_generations, "kind IN ('exercise', 'recipe')", name: "ai_generations_kind_check"
    add_check_constraint :ai_generations, "status IN ('queued', 'running', 'succeeded', 'partial', 'failed')",
                         name: "ai_generations_status_check"
    add_check_constraint :ai_generations, "count BETWEEN 1 AND 10", name: "ai_generations_count_check"
  end
end
