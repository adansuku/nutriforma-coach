# frozen_string_literal: true

module Calendar
  # Puts a client's plans back as they were before an operation (NUTRI-048),
  # from its payload (see CalendarOperation):
  #   1. deletes the sessions and meals it created that still exist, except
  #      the completed ones (kept and reported);
  #   2. restores the rows it removed, with their original ids
  #      (Calendar::Snapshot);
  #   3. moves the items it moved back to their plan, day and position;
  #   4. deletes the plans it created that ended up empty;
  #   5. puts back the values it changed (kind "adjustment", NUTRI-061),
  #      except on completed items (kept). Counted in `restored`.
  # → { deleted: { sessions:, meals:, training_plans:, nutrition_plans: },
  #     restored: { sessions:, meals: }, moved_back:, kept: [{ type:, id: }],
  #     not_restored: [{ type:, id: }] }
  class Revert
    MOVABLE = { "session" => [ Session, TrainingPlan, :training_plan_id ],
                "meal" => [ Meal, NutritionPlan, :nutrition_plan_id ] }.freeze

    def initialize(operation)
      @operation = operation
      @payload = operation.payload
      @created = @payload.fetch("created", {})
    end

    def call
      deleted_sessions, deleted_meals = delete_created
      restored = Snapshot.restore(sessions: @payload.dig("removed", "sessions"), meals: @payload.dig("removed", "meals"))
      moved_back = move_back
      changed_back = restore_values
      restored_counts = restored[:restored].symbolize_keys
      restored_counts.merge!(changed_back) { |_key, a, b| a + b }
      { deleted: { sessions: deleted_sessions, meals: deleted_meals, **delete_empty_plans },
        restored: restored_counts, moved_back: moved_back, kept: @kept,
        not_restored: restored[:not_restored] }
    end

    private

    def delete_created
      session_ids = Array(@created["sessions"])
      meal_ids = Array(@created["meals"])
      completed = Completion.where(user_id: @operation.client_id, kind: %w[session meal], entity_id: session_ids + meal_ids)
                            .pluck(:entity_id)
      @kept = (completed & session_ids).map { |id| { type: "session", id: id } } +
              (completed & meal_ids).map { |id| { type: "meal", id: id } }
      SessionExercise.where(session_id: session_ids - completed).delete_all
      [ Session.where(id: session_ids - completed).delete_all, Meal.where(id: meal_ids - completed).delete_all ]
    end

    def move_back
      Array(@payload["moved"]).count do |move|
        model, plan_model, plan_key = MOVABLE.fetch(move["type"])
        next false unless plan_model.exists?(id: move["from_plan_id"])

        model.where(id: move["id"]).update_all(plan_key => move["from_plan_id"], day: move["from_day"],
                                                position: move["from_position"]).positive?
      end
    end

    # → { sessions:, meals: } put back to their previous values.
    def restore_values
      updated = @payload.fetch("updated", {})
      exercises = Array(updated["session_exercises"])
      session_of = SessionExercise.where(id: exercises.map { |row| row["id"] }).pluck(:id, :session_id).to_h
      meals = keep_completed("meal", Array(updated["meals"])) { |row| row["id"] }
      sessions = keep_completed("session", Array(updated["sessions"])) { |row| row["id"] }
      exercises = keep_completed("session", exercises) { |row| session_of[row["id"]] }
      exercises = keep_completed("exercise", exercises) { |row| row["id"] }

      Array(updated["nutrition_plans"]).each { |row| write_back(NutritionPlan, row) }
      restored_sessions = sessions.filter_map { |row| row["id"] if write_back(Session, row) }
      restored_sessions |= exercises.filter_map { |row| session_of[row["id"]] if write_back(SessionExercise, row) }
      { sessions: restored_sessions.size, meals: meals.count { |row| write_back(Meal, row) } }
    end

    # Drops the rows of completed items (the block gives each row's item id)
    # and reports them in `kept`.
    def keep_completed(kind, rows)
      completed = Completion.where(user_id: @operation.client_id, kind: kind, entity_id: rows.filter_map { |row| yield(row) })
                            .pluck(:entity_id).to_set
      @kept |= completed.map { |id| { type: kind, id: id } }
      rows.reject { |row| completed.include?(yield(row)) }
    end

    def write_back(model, row)
      model.where(id: row["id"]).update_all(row.except("id")).positive?
    end

    def delete_empty_plans
      { training_plans: TrainingPlan.where(id: Array(@created["training_plans"])).where.missing(:sessions).delete_all,
        nutrition_plans: NutritionPlan.where(id: Array(@created["nutrition_plans"])).where.missing(:meals).delete_all }
    end
  end
end
