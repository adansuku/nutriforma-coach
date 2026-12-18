# frozen_string_literal: true

# The athlete's feedback on a session (NUTRI-054): skipped, RPE and comment.
# session_id has no FK on purpose, like completions: plans are regenerated in
# place and the event must survive.
class CreateSessionFeedbacks < ActiveRecord::Migration[8.0]
  def change
    create_table :session_feedbacks, id: :uuid do |t|
      t.references :user, null: false, foreign_key: true, type: :uuid, index: false
      t.uuid :session_id, null: false
      t.uuid :plan_id, null: false
      t.boolean :skipped, null: false, default: false
      t.integer :rpe
      t.text :comment

      t.timestamps
    end

    add_index :session_feedbacks, %i[user_id session_id], unique: true
    add_check_constraint :session_feedbacks, "rpe BETWEEN 1 AND 10", name: "session_feedbacks_rpe_range"
  end
end
