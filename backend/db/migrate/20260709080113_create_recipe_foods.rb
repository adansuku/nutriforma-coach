class CreateRecipeFoods < ActiveRecord::Migration[8.0]
  def change
    create_table :recipe_foods, id: :uuid do |t|
      t.references :recipe, null: false, foreign_key: true, type: :uuid
      t.references :food, null: false, foreign_key: true, type: :uuid
      t.float :quantity_g
      t.string :note

      t.timestamps
    end
  end
end
