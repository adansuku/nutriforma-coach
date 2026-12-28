class CreateMeasurements < ActiveRecord::Migration[8.0]
  def change
    create_table :measurements, id: :uuid do |t|
      t.references :user, null: false, foreign_key: true, type: :uuid
      t.date :date
      t.float :weight
      t.float :body_fat_pct
      t.jsonb :measurements           # waist, hip, arm… (JSON)
      t.string :photo_url

      t.timestamps
    end

    add_index :measurements, %i[user_id date]
  end
end
