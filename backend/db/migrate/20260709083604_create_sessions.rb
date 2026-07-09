class CreateSessions < ActiveRecord::Migration[8.0]
  def change
    create_table :sessions, id: :uuid do |t|
      t.references :training_plan, null: false, foreign_key: true, type: :uuid
      t.integer :day
      t.string :type
      t.integer :duration_minutes

      t.timestamps
    end
  end
end
