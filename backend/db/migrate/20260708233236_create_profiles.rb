class CreateProfiles < ActiveRecord::Migration[8.0]
  def change
    create_table :profiles, id: :uuid do |t|
      t.references :user, null: false, foreign_key: true, type: :uuid
      t.integer :age
      t.string :sex
      t.float :weight
      t.float :height
      t.float :body_fat_pct
      t.string :goal
      t.string :sport
      t.string :level
      t.integer :days_per_week
      t.integer :session_minutes
      t.string :equipment
      t.string :diet_prefs
      t.string :allergies

      t.timestamps
    end
  end
end
