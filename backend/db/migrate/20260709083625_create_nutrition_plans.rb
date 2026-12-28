class CreateNutritionPlans < ActiveRecord::Migration[8.0]
  def change
    create_table :nutrition_plans, id: :uuid do |t|
      t.references :user, null: false, foreign_key: true, type: :uuid
      t.date :starts_on
      t.integer :week
      t.integer :target_kcal
      t.float :protein
      t.float :carbs
      t.float :fat

      t.timestamps
    end
  end
end
