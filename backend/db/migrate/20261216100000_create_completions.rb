# frozen_string_literal: true

# Completion events (NUTRI-024): the user marks an exercise, a session or a
# meal as done. entity_id has no FK on purpose: plans are regenerated in
# place (sessions/meals destroyed and recreated), and the event must survive.
class CreateCompletions < ActiveRecord::Migration[8.0]
  def change
    create_table :completions, id: :uuid do |t|
      t.references :user, null: false, foreign_key: true, type: :uuid, index: false
      t.string :kind, null: false
      t.uuid :entity_id, null: false
      t.uuid :plan_id, null: false
      t.integer :week
      t.integer :day
      t.uuid :catalog_id
      t.string :source, null: false, default: "user"
      t.integer :kcal
      t.float :protein
      t.float :carbs
      t.float :fat
      t.datetime :completed_at, null: false

      t.timestamps
    end

    add_index :completions, %i[user_id kind entity_id], unique: true
    add_index :completions, %i[user_id plan_id]
  end
end
