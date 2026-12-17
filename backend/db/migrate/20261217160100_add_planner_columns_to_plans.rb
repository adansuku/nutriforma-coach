# frozen_string_literal: true

# NUTRI-048: plans become editable by a coach. Additive only:
#   - plans, sessions and meals gain `origin` (engine|coach|ai, existing rows
#     are engine) and `source_block_id` (the block they were copied from,
#     nulled if the block is deleted);
#   - sessions and meals gain what a block carries (name, sport, notes,
#     time…), an order within the day (`position`) and the calendar
#     operation that created them (nulled if the log row goes away);
#   - session exercises gain the generic prescription columns of a block
#     exercise plus its sport `metrics`.
class AddPlannerColumnsToPlans < ActiveRecord::Migration[8.0]
  ORIGIN_TABLES = %i[training_plans nutrition_plans sessions meals].freeze

  def change
    ORIGIN_TABLES.each do |table|
      add_column table, :origin, :string, null: false, default: "engine"
      add_reference table, :source_block, type: :uuid, index: true, foreign_key: { to_table: :blocks, on_delete: :nullify }
    end

    add_session_columns
    add_session_exercise_columns
    add_meal_columns
  end

  private

  def add_session_columns
    add_column :sessions, :name, :string
    add_column :sessions, :sport, :string
    add_column :sessions, :notes, :text
    add_column :sessions, :position, :integer, null: false, default: 0
    add_reference :sessions, :calendar_operation, type: :uuid, index: true, foreign_key: { on_delete: :nullify }
  end

  def add_session_exercise_columns
    add_column :session_exercises, :duration_seconds, :integer
    add_column :session_exercises, :distance_m, :integer
    add_column :session_exercises, :rounds, :integer
    add_column :session_exercises, :intensity, :string
    add_column :session_exercises, :notes, :text
    add_column :session_exercises, :metrics, :jsonb, null: false, default: {}
  end

  def add_meal_columns
    add_column :meals, :time, :string
    add_column :meals, :notes, :text
    add_column :meals, :position, :integer, null: false, default: 0
    add_reference :meals, :calendar_operation, type: :uuid, index: true, foreign_key: { on_delete: :nullify }
  end
end
