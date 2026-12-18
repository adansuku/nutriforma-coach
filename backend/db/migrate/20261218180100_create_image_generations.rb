# frozen_string_literal: true

# NUTRI-057: one AI image generation of an image style. Today only previews
# on a sample library item; NUTRI-058 reuses it for library images. Additive:
# a new table. `provider`/`model` are the ones actually used (the fake when
# the real provider has no key).
#
# Foreign keys:
#   - image_style and organization cascade: the history goes with them;
#   - user / admin nullify: the generation outlives who asked for it.
# `sample_id` has no foreign key (polymorphic Recipe/Exercise): a deleted
# sample fails the run with `sample_missing`.
class CreateImageGenerations < ActiveRecord::Migration[8.1]
  def change
    create_table :image_generations, id: :uuid do |t|
      t.references :image_style, type: :uuid, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.references :organization, type: :uuid, index: false, foreign_key: { on_delete: :cascade }
      t.references :user, type: :uuid, index: true, foreign_key: { on_delete: :nullify }
      t.references :admin, type: :uuid, index: true, foreign_key: { on_delete: :nullify }
      t.string :sample_type, null: false
      t.uuid :sample_id, null: false
      t.string :provider, null: false
      t.string :model, null: false
      t.text :prompt, null: false
      t.text :negative_prompt
      t.string :aspect_ratio, null: false
      t.integer :seed
      t.string :status, null: false, default: "queued"
      t.string :error_code
      t.decimal :estimated_cost_usd, precision: 10, scale: 4, null: false, default: 0
      t.datetime :started_at
      t.datetime :finished_at

      t.timestamps
    end

    add_index :image_generations, %i[image_style_id created_at]
    add_index :image_generations, %i[organization_id created_at]
    add_index :image_generations, %i[sample_type sample_id]
    add_check_constraint :image_generations, "status IN ('queued', 'running', 'succeeded', 'failed')",
                         name: "image_generations_status_check"
    add_check_constraint :image_generations, "sample_type IN ('Recipe', 'Exercise')",
                         name: "image_generations_sample_type_check"
  end
end
