# frozen_string_literal: true

module Library
  # An organization's library of exercises (NUTRI-045). Besides the common
  # filters of ItemsQuery: exact `muscle_group`, `equipment`, `level` and
  # `type`, and `sport` (with the content it shares, Sport.content_keys).
  class ExercisesQuery < ItemsQuery
    EXACT_FILTERS = %i[muscle_group equipment level type].freeze
    FILTERS = [ :sport, *EXACT_FILTERS ].freeze

    private

    def model
      Exercise
    end

    def filter(scope, filters)
      scope = scope.where(sport: Sport.content_keys(filters[:sport].to_s)) if filters[:sport].present?
      EXACT_FILTERS.reduce(scope) do |relation, key|
        filters[key].present? ? relation.where(key => filters[key].to_s) : relation
      end
    end
  end
end
