# frozen_string_literal: true

# NUTRI-055: tokens and estimated cost of every AI call, the base of the
# monthly quota per organization. Additive: a new table; rows are never
# updated, so only created_at.
#
# Foreign keys:
#   - organization cascades: usage goes with the organization;
#   - ai_generation nullifies: the usage (and its cost) is kept.
class CreateAiUsages < ActiveRecord::Migration[8.0]
  def change
    create_table :ai_usages, id: :uuid do |t|
      t.references :organization, type: :uuid, index: false, foreign_key: { on_delete: :cascade }
      t.references :ai_generation, type: :uuid, index: true, foreign_key: { on_delete: :nullify }
      t.string :model, null: false
      t.integer :input_tokens, null: false, default: 0
      t.integer :output_tokens, null: false, default: 0
      t.decimal :cost_usd, precision: 10, scale: 6, null: false, default: 0
      t.datetime :created_at, null: false
    end

    add_index :ai_usages, %i[organization_id created_at]
  end
end
