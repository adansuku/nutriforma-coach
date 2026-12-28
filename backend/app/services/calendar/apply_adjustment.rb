# frozen_string_literal: true

module Calendar
  # Applies a coach's weekly adjustment to the next 7 days (tomorrow..today+7)
  # of a client whose coach plans by hand (NUTRI-061), as one undoable
  # operation (kind "adjustment"):
  #   kcal   → servings of the not-completed meals and the targets of their
  #            nutrition plans, × (1 + kcal_pct/100);
  #   volume → sets of the not-completed sessions' exercises, or
  #            duration_minutes of a session with no sets.
  # Completed items (exercises too) never change. `payload.updated` keeps the previous values
  # (Calendar::Revert restores them).
  #
  # → Calendar::Result: operation (nil when nothing changes) and report
  #   { counts: { meals:, sessions:, nutrition_plans: } }.
  # Errors: ActiveRecord::RecordNotFound (link of another organization);
  # Calendar::Error client_not_active, engine_plans_enabled.
  class ApplyAdjustment
    include ClientLock

    DAYS = 7
    TARGETS = %w[target_kcal protein carbs fat].freeze

    def initialize(organization:, coach_client:, performed_by:, today:, kcal_pct:, volume_delta:)
      @organization = organization
      @coach_client = coach_client
      @performed_by = performed_by
      @from = today + 1
      @to = today + DAYS
      @kcal_pct = kcal_pct.to_i
      @volume_delta = volume_delta.to_f
    end

    def call
      ensure_client!(@organization, @coach_client)
      with_client_lock(@organization, @coach_client) { write }
    end

    private

    def write
      @updated = { "meals" => [], "nutrition_plans" => [], "session_exercises" => [], "sessions" => [] }
      items = DatedItems.new(client: @coach_client.client, from: @from, to: @to)
      scale_meals(pending(items, :meal)) unless @kcal_pct.zero?
      sessions = @volume_delta.zero? ? 0 : scale_sessions(pending(items, :session))
      counts = { meals: @updated["meals"].size, sessions: sessions, nutrition_plans: @updated["nutrition_plans"].size }
      Result.new(operation: (record_operation if @updated.values.any?(&:present?)), report: { counts: counts })
    end

    def pending(items, kind)
      found = []
      items.each_item(kind) { |_date, item| found << item unless items.completed?(item) }
      found
    end

    def scale_meals(meals)
      meals.each { |meal| change("meals", meal, "servings" => Checkins::AdjustmentScaling.servings(meal.servings, @kcal_pct)) }
      NutritionPlan.where(id: meals.map(&:nutrition_plan_id).uniq).find_each do |plan|
        change("nutrition_plans", plan,
               TARGETS.index_with { |name| Checkins::AdjustmentScaling.target(plan[name], @kcal_pct) })
      end
    end

    # → how many sessions changed.
    def scale_sessions(sessions)
      sessions.count do |session|
        rows = session.session_exercises.select(&:sets)
        if rows.any?
          pending_exercises(rows).map { |row| change("session_exercises", row, "sets" => scaled_volume(row.sets)) }.any?
        else
          change("sessions", session, "duration_minutes" => scaled_volume(session.duration_minutes))
        end
      end
    end

    def pending_exercises(rows)
      done = Completion.where(user_id: @coach_client.client_id, kind: "exercise", entity_id: rows.map(&:id))
                       .pluck(:entity_id).to_set
      rows.reject { |row| done.include?(row.id) }
    end

    def scaled_volume(value)
      Checkins::AdjustmentScaling.volume(value, @volume_delta)
    end

    # Writes the values that differ, keeping the previous ones for undo.
    # update_all (no updated_at) so an undo leaves the row exactly as it was.
    def change(table, record, values)
      values = values.reject { |name, value| record[name] == value }
      return false if values.empty?

      @updated[table] << values.keys.index_with { |name| record[name] }.merge("id" => record.id)
      record.class.where(id: record.id).update_all(values)
      true
    end

    def record_operation
      CalendarOperation.create!(organization: @organization, client: @coach_client.client, performed_by: @performed_by,
                                kind: "adjustment", starts_on: @from, ends_on: @to,
                                payload: { "updated" => @updated,
                                           "options" => { "delta_kcal" => @kcal_pct, "delta_volume" => @volume_delta } })
    end
  end
end
