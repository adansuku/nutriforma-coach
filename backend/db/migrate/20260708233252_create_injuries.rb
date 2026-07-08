class CreateInjuries < ActiveRecord::Migration[8.0]
  def change
    create_table :injuries, id: :uuid do |t|
      t.references :profile, null: false, foreign_key: true, type: :uuid
      t.string :area
      t.string :note

      t.timestamps
    end
  end
end
