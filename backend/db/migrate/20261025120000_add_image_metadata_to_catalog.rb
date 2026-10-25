# frozen_string_literal: true

# Catalog images: where each photo came from (stock / own / ai / placeholder)
# plus the credit line the backoffice shows. See docs/08-diseno/imagenes.md.
class AddImageMetadataToCatalog < ActiveRecord::Migration[8.0]
  def change
    add_column :recipes, :image_origin, :string
    add_column :recipes, :image_credit, :string
    add_column :exercises, :image_origin, :string
    add_column :exercises, :image_credit, :string
  end
end
