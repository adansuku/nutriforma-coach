# frozen_string_literal: true

module Calendar
  # Full copy of the rows an operation removes, kept in its payload so undo
  # puts them back with their original ids and timestamps (NUTRI-048).
  #   dump_session(session) → its columns + "session_exercises" => [columns]
  #   dump_meal(meal)       → its columns
  # Times keep microseconds, so a restored row equals the removed one.
  #   restore(sessions:, meals:) → { restored: { "sessions" => n, "meals" => n },
  #     not_restored: [{ "type", "id" }] }
  # A row whose plan (or recipe) no longer exists is not restored; a block
  # or operation it pointed to that is gone is nulled (as the FK would);
  # an exercise row whose exercise is gone is dropped; a row whose id is
  # back already is skipped.
  module Snapshot
    module_function

    def dump_session(session)
      columns(session).merge("session_exercises" => session.session_exercises.map { |row| columns(row) })
    end

    def dump_meal(meal)
      columns(meal)
    end

    def columns(record)
      record.attributes.slice(*record.class.column_names).transform_values do |value|
        value.respond_to?(:utc) ? value.utc.iso8601(6) : value
      end
    end

    def restore(sessions:, meals:)
      session_rows, missing_sessions = restorable(Session, sessions, TrainingPlan, "training_plan_id")
      meal_rows, missing_meals = restorable(Meal, meals, NutritionPlan, "nutrition_plan_id")
      Session.insert_all!(session_rows.map { |row| row.except("session_exercises") }, record_timestamps: false) if session_rows.any?
      insert_exercises(session_rows.flat_map { |row| row["session_exercises"] })
      Meal.insert_all!(meal_rows, record_timestamps: false) if meal_rows.any?

      { restored: { "sessions" => session_rows.size, "meals" => meal_rows.size },
        not_restored: missing_sessions.map { |id| { "type" => "session", "id" => id } } +
          missing_meals.map { |id| { "type" => "meal", "id" => id } } }
    end

    # Rows that can go back, with dangling optional references nulled, and
    # the ids of the ones that can't (their plan or recipe is gone).
    def restorable(model, rows, plan_model, plan_key)
      rows = Array(rows)
      back = model.where(id: rows.map { |row| row["id"] }).pluck(:id)
      rows = rows.reject { |row| back.include?(row["id"]) }
      plans = plan_model.where(id: rows.map { |row| row[plan_key] }).pluck(:id)
      recipes = model == Meal ? Recipe.where(id: rows.map { |row| row["recipe_id"] }).pluck(:id) : nil
      kept, missing = rows.partition { |row| plans.include?(row[plan_key]) && (recipes.nil? || recipes.include?(row["recipe_id"])) }
      [ null_dangling(kept), missing.map { |row| row["id"] } ]
    end

    def null_dangling(rows)
      blocks = Block.where(id: rows.map { |row| row["source_block_id"] }.compact).pluck(:id)
      operations = CalendarOperation.where(id: rows.map { |row| row["calendar_operation_id"] }.compact).pluck(:id)
      rows.map do |row|
        row.merge("source_block_id" => (row["source_block_id"] if blocks.include?(row["source_block_id"])),
                  "calendar_operation_id" => (row["calendar_operation_id"] if operations.include?(row["calendar_operation_id"])))
      end
    end

    def insert_exercises(rows)
      exercises = Exercise.where(id: rows.map { |row| row["exercise_id"] }).pluck(:id)
      rows = rows.select { |row| exercises.include?(row["exercise_id"]) }
      SessionExercise.insert_all!(rows, record_timestamps: false) if rows.any?
    end
  end
end
