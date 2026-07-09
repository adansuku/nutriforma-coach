class CreateSessionExercises < ActiveRecord::Migration[8.0]
  def change
    create_table :session_exercises, id: :uuid do |t|
      t.references :session, null: false, foreign_key: true, type: :uuid
      t.references :exercise, null: false, foreign_key: true, type: :uuid
      t.integer :sets
      t.string :reps
      t.integer :rpe
      t.integer :rest_seconds
      t.integer :position

      t.timestamps
    end
  end
end
