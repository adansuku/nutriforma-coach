class CreateGoals < ActiveRecord::Migration[8.0]
  def change
    create_table :goals, id: :uuid do |t|
      t.references :profile, null: false, foreign_key: true, type: :uuid
      t.string :event_type
      t.date :target_date, null: false
      t.string :target_metric
      t.string :starting_level
      t.integer :priority
      t.string :status, default: "active"

      t.timestamps
    end
  end
end
