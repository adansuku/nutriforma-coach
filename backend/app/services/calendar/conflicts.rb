# frozen_string_literal: true

module Calendar
  # What already sits on the dates an operation writes to (NUTRI-048),
  # read before writing: per date, the sessions (when it writes sessions)
  # and the meals (all of them, or only those of its types for a `meal`
  # block). Dates with nothing are left out.
  #   → [{ date:, sessions: [{ id:, type:, name:, origin:, completed: }],
  #        meals: [{ id:, type:, recipe_id:, origin:, completed: }] }]
  class Conflicts
    def self.call(items:, sessions:, meals:, meals_by_type: false)
      session_dates = sessions.map(&:date).uniq
      meal_types = meals.group_by(&:date).transform_values { |drafts| drafts.map(&:type).uniq }
      (session_dates | meal_types.keys).sort.filter_map do |date|
        existing_sessions = session_dates.include?(date) ? items.sessions_on(date) : []
        existing_meals = meal_types.key?(date) ? items.meals_on(date) : []
        existing_meals = existing_meals.select { |meal| meal_types[date].include?(meal.type) } if meals_by_type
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
