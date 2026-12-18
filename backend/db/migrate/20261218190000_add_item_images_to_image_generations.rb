# frozen_string_literal: true

# NUTRI-058: AI images of library items reuse image_generations. Additive:
#   - purpose: `preview` (NUTRI-057, default) or `item` (a draft image of the
#     sample, which is then the target item);
#   - batch_id: groups the generations of one batch action;
#   - review_status: NULL for previews and unfinished items; `pending` once an
#     item generation succeeded, then `approved` or `discarded`;
#   - variation_note, attempts (provider retries) and reviewed_at.
# ai_usages.image_generation_id links the cost of each succeeded generation
# (nullify, like ai_generation_id); organizations.image_monthly_budget_usd
# overrides the default monthly image budget.
class AddItemImagesToImageGenerations < ActiveRecord::Migration[8.1]
  def change
    add_column :image_generations, :purpose, :string, null: false, default: "preview"
    add_column :image_generations, :batch_id, :uuid
    add_column :image_generations, :review_status, :string
    add_column :image_generations, :variation_note, :string, limit: 200
    add_column :image_generations, :attempts, :integer, null: false, default: 0
    add_column :image_generations, :reviewed_at, :datetime
    add_index :image_generations, :batch_id
    add_index :image_generations, %i[sample_type sample_id review_status], name: "index_image_generations_on_sample_and_review"
    add_check_constraint :image_generations, "purpose IN ('preview', 'item')", name: "image_generations_purpose_check"
    add_check_constraint :image_generations, "review_status IS NULL OR review_status IN ('pending', 'approved', 'discarded')",
                         name: "image_generations_review_status_check"

    add_reference :ai_usages, :image_generation, type: :uuid, index: true, foreign_key: { on_delete: :nullify }
    add_column :organizations, :image_monthly_budget_usd, :decimal, precision: 10, scale: 2
  end
end
