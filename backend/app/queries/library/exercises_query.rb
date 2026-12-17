# frozen_string_literal: true

module Library
  # An organization's library of exercises (NUTRI-045). Besides the common
  # filters of ItemsQuery: exact `sport`, `muscle_group`, `equipment`,
  # `level` and `type`.
  class ExercisesQuery < ItemsQuery
    EXACT_FILTERS = %i[sport muscle_group equipment level type].freeze

    private

    def model
      Exercise
    end

    def filter(scope, filters)
      EXACT_FILTERS.reduce(scope) do |relation, key|
        filters[key].present? ? relation.where(key => filters[key].to_s) : relation
      end
    end
  end
end
