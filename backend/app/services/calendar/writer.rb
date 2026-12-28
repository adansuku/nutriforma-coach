# frozen_string_literal: true

module Calendar
  # The only place that writes dated items for a calendar operation
  # (NUTRI-048). Items go to the client's plan of their date
  # (Calendar::PlanWindows), after the date's existing items (position),
  # with the operation's origin (unless the draft brings its own: a copy
  # keeps the source row's) and id.
  #
  #   write(sessions, meals, replace:, meals_by_type:) → removes first when
  #     replacing (training: the date's sessions; meals: the date's meals,
  #     or only those of the drafts' types when `meals_by_type`), then adds
  #     the drafts in date order.
  #   clear(dates, kinds) → removes every item of those kinds on those
  #     dates (copy and engine draft replace their whole range).
  #   remove(kind, date, item) → snapshot + delete; a completed item is
  #     never removed: it is kept and reported in `kept`.
  #   payload → { "created" => { plans, sessions, meals ids },
  #               "removed" => { "sessions" => [snapshots], "meals" => [snapshots] } }
  #   kept / counts → for the operation's report.
  class Writer
    attr_reader :kept

    def initialize(operation:, client:, origin:, items:, nutrition_targets: nil)
      @operation = operation
      @origin = origin
      @items = items
      @plans = PlanWindows.new(client: client, operation: operation, origin: origin, nutrition_targets: nutrition_targets)
      @created = { session: [], meal: [] }
      @removed = { session: [], meal: [] }
      @kept = []
    end

    def write(sessions, meals, replace:, meals_by_type: false)
      clear_drafts_dates(sessions, meals, meals_by_type) if replace
      sessions.sort_by.with_index { |draft, index| [ draft.date, index ] }.each { |draft| add_session(draft) }
      meals.sort_by.with_index { |draft, index| [ draft.date, index ] }.each { |draft| add_meal(draft) }
    end

    def clear(dates, kinds)
      kinds.each do |kind|
        dates.each do |date|
          (kind == :session ? @items.sessions_on(date) : @items.meals_on(date)).dup.each { |item| remove(kind, date, item) }
        end
      end
    end

    def remove(kind, date, item)
      return @kept << { type: kind.to_s, id: item.id, date: date } if @items.completed?(item)

      @removed[kind] << (kind == :session ? Snapshot.dump_session(item) : Snapshot.dump_meal(item))
      SessionExercise.where(session_id: item.id).delete_all if kind == :session
      item.class.where(id: item.id).delete_all
      @items.remove(kind, date, item)
    end

    def payload
      { "created" => @plans.created.merge("sessions" => @created[:session], "meals" => @created[:meal]),
        "removed" => { "sessions" => @removed[:session], "meals" => @removed[:meal] } }
    end

    def counts
      { sessions: @created[:session].size, meals: @created[:meal].size,
        plans_created: @plans.created.values.sum(&:size),
        sessions_removed: @removed[:session].size, meals_removed: @removed[:meal].size }
    end

    private

    def clear_drafts_dates(sessions, meals, meals_by_type)
      sessions.map(&:date).uniq.each do |date|
        @items.sessions_on(date).dup.each { |session| remove(:session, date, session) }
      end
      meals.group_by(&:date).each do |date, drafts|
        types = drafts.map(&:type).uniq if meals_by_type
        @items.meals_on(date).select { |meal| types.nil? || types.include?(meal.type) }
              .each { |meal| remove(:meal, date, meal) }
      end
    end

    def add_session(draft)
      session = create(:session, draft) { |plan, attributes| plan.sessions.create!(attributes) }
      draft.exercises.each { |attributes| session.session_exercises.create!(attributes) }
    end

    def add_meal(draft)
      create(:meal, draft) { |plan, attributes| plan.meals.create!(attributes) }
    end

    def create(kind, draft)
      plan = @plans.plan_for(kind == :session ? :training : :nutrition, draft.date)
      item = yield plan, { origin: @origin }.merge(draft.attributes)
                                            .merge(day: (draft.date - plan.starts_on).to_i + 1,
                                                   position: @items.next_position(kind, draft.date),
                                                   calendar_operation_id: @operation.id)
      @items.add(kind, draft.date, item)
      @created[kind] << item.id
      item
    end
  end
end
