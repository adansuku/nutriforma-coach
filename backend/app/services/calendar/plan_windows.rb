# frozen_string_literal: true

module Calendar
  # Finds the client's plan of a date, or creates it (NUTRI-048). The window
  # comes from Calendar::WeekGrid over the client's plans (loaded once, and
  # the ones created here join the list). A new plan gets:
  #   origin ← the operation's, source_block_id ← its block,
  #   week ← max(week) + 1 of that type (creation ordinal: callers go in
  #   date order), training status "active", nutrition targets from
  #   Calendar::NutritionTargets (or the ones given, e.g. an engine draft's).
  #   created → { "training_plans" => [ids], "nutrition_plans" => [ids] }
  class PlanWindows
    TYPES = { training: TrainingPlan, nutrition: NutritionPlan }.freeze

    def initialize(client:, operation:, origin:, nutrition_targets: nil)
      @client = client
      @operation = operation
      @origin = origin
      @nutrition_targets = nutrition_targets
      @plans = {}
      @created = { training: [], nutrition: [] }
    end

    def plan_for(type, date)
      start = WeekGrid.new(starts_ons: plans(type).map(&:starts_on),
                           fallback_starts_ons: plans(other(type)).map(&:starts_on)).window_start(date)
      plans(type).select { |plan| plan.starts_on == start }.max_by { |plan| plan.week.to_i } || create(type, start)
    end

    def created
      TYPES.to_h { |type, model| [ model.table_name, @created[type].map(&:id) ] }
    end

    private

    def plans(type)
      @plans[type] ||= TYPES.fetch(type).where(user_id: @client.id).to_a
    end

    def other(type)
      type == :training ? :nutrition : :training
    end

    def create(type, starts_on)
      attributes = { starts_on: starts_on, week: (plans(type).filter_map(&:week).max || 0) + 1, origin: @origin,
                     source_block_id: @operation.block_id }
      attributes.merge!(type == :training ? { status: "active" } : nutrition_targets)
      plan = TYPES.fetch(type).create!(attributes.merge(user_id: @client.id))
      @created[type] << plan
      plans(type) << plan
      plan
    end

    def nutrition_targets
      @nutrition_targets ||= NutritionTargets.for(@client)
    end
  end
end
