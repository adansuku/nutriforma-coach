class CreateCheckins < ActiveRecord::Migration[8.0]
  def change
    create_table :checkins, id: :uuid do |t|
      t.references :user, null: false, foreign_key: true, type: :uuid
      t.integer :week
      t.date :date
      t.float :weight
      t.integer :energy
      t.integer :hunger
      t.integer :sleep
      t.integer :adherence
      t.integer :workouts_done
      t.integer :digest_bloating
      t.integer :digest_transit
      t.integer :rpe
      t.integer :performance
      t.string :discomfort
      t.jsonb :extras                 # escape valve for new signals without migration

      t.timestamps
    end

    add_index :checkins, %i[user_id week], unique: true
  end
end
