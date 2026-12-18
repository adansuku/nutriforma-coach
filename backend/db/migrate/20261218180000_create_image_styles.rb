# frozen_string_literal: true

# NUTRI-057: image styles (provider, model, prompts, framing, references).
# Additive: a new table. `organization_id` NULL is a global (staff) style.
#
# Foreign keys:
#   - organization cascades: the styles go with the organization;
#   - created_by nullifies: the style outlives its author.
# At most one active style per scope and item kind (two partial unique
# indexes: an organization's, and the global one where organization_id is NULL).
class CreateImageStyles < ActiveRecord::Migration[8.1]
  def change
    create_table :image_styles, id: :uuid do |t|
      t.references :organization, type: :uuid, index: true, foreign_key: { on_delete: :cascade }
      t.references :created_by, type: :uuid, index: true, foreign_key: { to_table: :users, on_delete: :nullify }
      t.string :name, null: false, limit: 80
      t.string :item_kind, null: false
      t.string :provider, null: false, default: "fal"
      t.string :model, null: false
      t.text :base_prompt, null: false
      t.text :negative_prompt
      t.string :aspect_ratio, null: false, default: "16:9"
      t.string :style_url, limit: 500
      t.integer :seed
      t.boolean :active, null: false, default: false

      t.timestamps
    end

    add_index :image_styles, %i[organization_id item_kind], unique: true,
                                                           where: "active AND organization_id IS NOT NULL",
                                                           name: "index_image_styles_one_active_per_organization"
    add_index :image_styles, :item_kind, unique: true, where: "active AND organization_id IS NULL",
                                         name: "index_image_styles_one_active_global"
    add_check_constraint :image_styles, "item_kind IN ('recipe', 'exercise')", name: "image_styles_item_kind_check"
    add_check_constraint :image_styles, "aspect_ratio IN ('16:9', '4:3', '1:1', '3:4', '9:16')",
                         name: "image_styles_aspect_ratio_check"
    add_check_constraint :image_styles, "seed IS NULL OR seed >= 0", name: "image_styles_seed_check"
  end
end
