# frozen_string_literal: true

module Calendar
  # The client's sessions and meals on a range of dates (NUTRI-048), from
  # all their plans (engine plans may overlap: an item's date is its plan's
  # starts_on + day - 1). Loaded in two queries, then kept in memory while
  # an operation removes and adds items, so positions and conflicts stay
  # right without reloading.
  #
  #   sessions_on(date) / meals_on(date) → items of the date by position
  #   completed?(item)  → the client marked it done (Completion)
  #   next_position(kind, date) → after the date's last item (0 when empty)
  #   each_item(kind) { |date, item| } → every loaded item of the kind
  class DatedItems
    DATE_SQL = {
      session: "training_plans.starts_on + (sessions.day - 1)",
      meal: "nutrition_plans.starts_on + (meals.day - 1)"
    }.freeze

    # The dates the given sessions and meals sit on.
    def self.dates_of(session_ids:, meal_ids:)
      Session.joins(:training_plan).where(id: session_ids).pluck(Arel.sql(DATE_SQL[:session])) +
        Meal.joins(:nutrition_plan).where(id: meal_ids).pluck(Arel.sql(DATE_SQL[:meal]))
    end

    # The client's sessions / meals dated from..to (each with `on_date`), by
    # position. Also used by the coach's calendar read (ClientCalendarQuery).
    def self.sessions_between(client, from, to)
      sessions_of(client.id, from, to)
    end

    # The same for one or several client user ids (the coach's dashboard,
    # NUTRI-050).
    def self.sessions_of(user_ids, from, to)
      Session.joins(:training_plan).where(training_plans: { user_id: user_ids })
             .where("#{DATE_SQL[:session]} BETWEEN ? AND ?", from, to)
             .select("sessions.*, #{DATE_SQL[:session]} AS on_date").order(:position, :created_at)
    end

    def self.meals_between(client, from, to)
      Meal.joins(:nutrition_plan).where(nutrition_plans: { user_id: client.id })
          .where("#{DATE_SQL[:meal]} BETWEEN ? AND ?", from, to)
          .select("meals.*, #{DATE_SQL[:meal]} AS on_date").order(:position, :created_at)
    end

    def initialize(client:, from:, to:)
      @client = client
      @items = { session: group(load_sessions(from, to)), meal: group(load_meals(from, to)) }
      @completed = load_completed
    end

    def sessions_on(date)
      @items[:session].fetch(date, [])
    end

    def meals_on(date)
      @items[:meal].fetch(date, [])
    end

    def completed?(item)
      @completed.include?(item.id)
    end

    def next_position(kind, date)
      (@items[kind].fetch(date, []).map(&:position).max || -1) + 1
    end

    # Yields (date, item) for every item of the kind; safe to remove while
    # iterating.
    def each_item(kind, &)
      @items[kind].flat_map { |date, items| items.map { |item| [ date, item ] } }.each { |pair| yield(*pair) }
    end

    def add(kind, date, item)
      (@items[kind][date] ||= []) << item
    end

    def remove(kind, date, item)
      @items[kind].fetch(date, []).delete(item)
    end

    private

    def load_sessions(from, to)
      self.class.sessions_between(@client, from, to).preload(:session_exercises).to_a
    end

    def load_meals(from, to)
      self.class.meals_between(@client, from, to).to_a
    end

    def group(items)
      items.group_by { |item| item.read_attribute("on_date") }
    end

    def load_completed
      ids = @items.values.flat_map { |by_date| by_date.values.flatten.map(&:id) }
      return Set.new if ids.empty?

      Completion.where(user_id: @client.id, kind: %w[session meal], entity_id: ids).pluck(:entity_id).to_set
    end
  end
end
