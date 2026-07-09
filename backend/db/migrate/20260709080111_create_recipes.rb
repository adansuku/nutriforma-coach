class CreateRecipes < ActiveRecord::Migration[8.0]
  def change
    create_table :recipes, id: :uuid do |t|
      t.string :name, null: false
      t.integer :base_servings, null: false, default: 1
      t.text :instructions
      # Cached macros (computed from ingredients; denormalized on purpose so
      # the generator reads them directly).
      t.integer :kcal
      t.float :protein
      t.float :carbs
      t.float :fat
      t.float :fiber_g                            # enables microbiota metrics
      t.jsonb :plant_species                       # distinct plants for diversity counter
      t.string :tags, array: true, default: []
      t.string :image_url
      t.string :status, null: false, default: "draft" # draft / published
      t.jsonb :ai_origin

      t.timestamps
    end

    add_index :recipes, :status
    add_index :recipes, :tags, using: :gin
  end
end
