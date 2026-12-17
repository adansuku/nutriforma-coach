# frozen_string_literal: true

# NUTRI-046: reusable blocks of an organization. One table for every kind
# (training session/week/program, and the nutrition kinds of NUTRI-047),
# `block_exercises` for the items of a session and `block_slots` for the
# composition (a week holds sessions, a program holds weeks or programs).
#
# Foreign keys:
#   - block_exercises.exercise_id and block_slots.child_block_id restrict:
#     an exercise or a block in use can't be deleted (422 `in_use`);
#   - the rows of a block cascade with it;
#   - created_by_id is nulled when the user is deleted.
# `copied_from_id` and `source_session_id` have no FK on purpose: the source
# of a duplicate, or the plan session, may be deleted later.
class CreateBlocks < ActiveRecord::Migration[8.0]
  def change
    create_table :blocks, id: :uuid do |t|
      t.references :organization, null: false, type: :uuid, index: false, foreign_key: true
      t.string :kind, null: false
      t.string :sport
      t.string :session_type
      t.string :name, null: false
      t.text :description
      t.string :tags, array: true, default: [], null: false
      t.string :status, null: false, default: "draft"
      t.string :source, null: false, default: "manual"
      t.references :created_by, type: :uuid, null: true, index: true,
                                foreign_key: { to_table: :users, on_delete: :nullify }
      t.uuid :copied_from_id
      t.uuid :source_session_id
      t.integer :version, null: false, default: 1

      t.timestamps
    end

    add_index :blocks, %i[organization_id kind]
    add_index :blocks, :tags, using: :gin

    create_table :block_exercises, id: :uuid do |t|
      t.references :block, null: false, type: :uuid, foreign_key: { on_delete: :cascade }
      t.references :exercise, null: false, type: :uuid, foreign_key: true
      t.integer :position, null: false, default: 0
      t.integer :sets
      t.string :reps
      t.integer :duration_seconds
      t.integer :distance_m
      t.string :intensity
      t.integer :rest_seconds
      t.integer :rounds
      t.text :notes
      t.jsonb :metrics, null: false, default: {}

      t.timestamps
    end

    create_table :block_slots, id: :uuid do |t|
      t.references :parent_block, null: false, type: :uuid, index: false,
                                  foreign_key: { to_table: :blocks, on_delete: :cascade }
      t.references :child_block, null: false, type: :uuid, index: true,
                                 foreign_key: { to_table: :blocks }
      t.integer :day_offset, null: false, default: 0
      t.integer :position, null: false, default: 0

      t.timestamps
    end

    add_index :block_slots, %i[parent_block_id day_offset position]
  end
end
