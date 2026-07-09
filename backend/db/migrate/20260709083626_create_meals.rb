class CreateMeals < ActiveRecord::Migration[8.0]
  def change
    create_table :meals, id: :uuid do |t|
      t.references :nutrition_plan, null: false, foreign_key: true, type: :uuid
      t.references :recipe, null: false, foreign_key: true, type: :uuid
      t.integer :day
      t.string :type
      t.float :servings

      t.timestamps
    end
  end
end
