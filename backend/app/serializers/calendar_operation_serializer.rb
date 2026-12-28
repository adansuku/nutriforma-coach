# frozen_string_literal: true

# A calendar operation (NUTRI-048, docs/03-api → §13): what was asked
# (`options`) and how much it wrote, without the snapshot payload.
class CalendarOperationSerializer
  FIELDS = %i[id kind mode block_id reapplied_from_id performed_by_id starts_on ends_on undone_at created_at].freeze

  def self.call(operation)
    payload = operation.payload
    FIELDS.index_with { |field| operation.public_send(field) }.merge(
      undone: operation.undone?, reapplicable: operation.reapplicable?, options: payload["options"],
      counts: counts(payload)
    )
  end

  def self.counts(payload)
    created = payload.fetch("created", {})
    removed = payload.fetch("removed", {})
    { sessions: Array(created["sessions"]).size, meals: Array(created["meals"]).size,
      plans_created: Array(created["training_plans"]).size + Array(created["nutrition_plans"]).size,
      sessions_removed: Array(removed["sessions"]).size, meals_removed: Array(removed["meals"]).size,
      moved: Array(payload["moved"]).size, changed: changed(payload.fetch("updated", {})) }
  end

  # Meals and sessions whose values an adjustment changed (NUTRI-061).
  def self.changed(updated)
    exercise_ids = Array(updated["session_exercises"]).map { |row| row["id"] }
    exercised = exercise_ids.empty? ? [] : SessionExercise.where(id: exercise_ids).distinct.pluck(:session_id)
    sessions = Array(updated["sessions"]).map { |row| row["id"] } | exercised
    Array(updated["meals"]).size + sessions.size
  end
  private_class_method :counts, :changed
end
