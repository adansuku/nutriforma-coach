class CreateFoods < ActiveRecord::Migration[8.0]
  def change
    create_table :foods, id: :uuid do |t|
      t.string :name, null: false
      t.string :source                          # usda / bedca / off / own
      t.string :source_ref                       # external id for traceability
      t.float :kcal_100g
      t.float :protein_100g
      t.float :carbs_100g
      t.float :fat_100g
      t.float :fiber_100g
      t.string :allergens, array: true, default: []
      t.string :tags, array: true, default: []
      t.string :household_unit
      t.string :status, null: false, default: "draft" # draft / published
      t.jsonb :ai_origin                          # null if manual; metadata if AI-generated

      t.timestamps
    end

    add_index :foods, :status
  end
end
