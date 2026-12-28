class CreateAdjustments < ActiveRecord::Migration[8.0]
  def change
    create_table :adjustments, id: :uuid do |t|
      t.references :checkin, null: false, foreign_key: true, type: :uuid
      t.date :date
      t.integer :delta_kcal
      t.float :delta_volume
      t.text :notes
      t.string :rule

      t.timestamps
    end
  end
end
