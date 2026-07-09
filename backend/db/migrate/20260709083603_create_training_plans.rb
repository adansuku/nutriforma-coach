class CreateTrainingPlans < ActiveRecord::Migration[8.0]
  def change
    create_table :training_plans, id: :uuid do |t|
      t.references :user, null: false, foreign_key: true, type: :uuid
      t.date :starts_on
      t.integer :week
      t.string :status

      t.timestamps
    end
  end
end
