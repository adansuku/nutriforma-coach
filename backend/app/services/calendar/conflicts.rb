# frozen_string_literal: true

module Calendar
  # What already sits on the dates an operation writes to (NUTRI-048),
  # read before writing: per date, the sessions (when it writes sessions)
  # and the meals (all of them, or only those of its types for a `meal`
  # block). Dates with nothing are left out. `on_dates` lists what sits on
  # given dates (copy and engine draft replace whole ranges).
  #   → [{ date:, sessions: [{ id:, type:, name:, origin:, completed: }],
  #        meals: [{ id:, type:, recipe_id:, origin:, completed: }] }]
  class Conflicts
    def self.call(items:, sessions:, meals:, meals_by_type: false)
      meal_types = meals.group_by(&:date).transform_values { |drafts| drafts.map(&:type).uniq }
      on_dates(items: items, session_dates: sessions.map(&:date).uniq, meal_dates: meal_types.keys,
               meal_types: (meal_types if meals_by_type))
    end

    # meal_types: { date => [types] } to list only those meals (nil = all).
    def self.on_dates(items:, session_dates:, meal_dates:, meal_types: nil)
      (session_dates | meal_dates).sort.filter_map do |date|
        existing_sessions = session_dates.include?(date) ? items.sessions_on(date) : []
        existing_meals = meal_dates.include?(date) ? items.meals_on(date) : []
        existing_meals = existing_meals.select { |meal| meal_types[date].include?(meal.type) } if meal_types
        next if existing_sessions.empty? && existing_meals.empty?

        { date: date, sessions: existing_sessions.map { |session| session_entry(session, items) },
          meals: existing_meals.map { |meal| meal_entry(meal, items) } }
      end
    end

    def self.session_entry(session, items)
      { id: session.id, type: session.type, name: session.name, origin: session.origin,
        completed: items.completed?(session) }
    end

    def self.meal_entry(meal, items)
      { id: meal.id, type: meal.type, recipe_id: meal.recipe_id, origin: meal.origin, completed: items.completed?(meal) }
    end
    private_class_method :session_entry, :meal_entry
  end
end
