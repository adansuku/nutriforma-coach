# frozen_string_literal: true

# NUTRI-114: global block templates. A block without organization belongs to
# Nutriforma (read-only for organizations) and is identified by
# `catalog_key`, the key of its entry in db/catalog/templates.
# Additive: relaxing NOT NULL deletes nothing. Rolling back puts NOT NULL
# back, so it fails (without losing data) while global blocks exist.
class AddGlobalTemplatesToBlocks < ActiveRecord::Migration[8.1]
  def change
    change_column_null :blocks, :organization_id, true
    add_column :blocks, :catalog_key, :string
    add_index :blocks, :catalog_key, unique: true
  end
end
