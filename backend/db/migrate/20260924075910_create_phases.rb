class CreatePhases < ActiveRecord::Migration[8.0]
  def change
    create_table :phases, id: :uuid do |t|
      t.references :goal, null: false, foreign_key: true, type: :uuid
      t.string :phase_type
      t.date :starts_on
      t.date :ends_on
      t.float :volume_multiplier
      t.string :intensity_note
      t.string :carb_band

      t.timestamps
    end
  end
end
