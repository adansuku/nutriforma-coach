class CreateExercises < ActiveRecord::Migration[8.0]
  def change
    create_table :exercises, id: :uuid do |t|
      t.string :name, null: false
      t.string :type                              # strength / cardio / mobility (STI disabled in model)
      t.string :muscle_group
      t.string :equipment
      t.string :sport
      t.string :level
      t.string :video_url
      t.string :image_url
      t.string :status, null: false, default: "draft" # draft / published
      t.jsonb :ai_origin

      t.timestamps
    end

    add_index :exercises, :status
    add_index :exercises, %i[sport equipment level]
  end
end
