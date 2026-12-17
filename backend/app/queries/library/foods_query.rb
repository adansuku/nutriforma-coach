# frozen_string_literal: true

module Library
  # An organization's library of foods (NUTRI-045). Besides the common
  # filters of ItemsQuery:
  #   tags               - comma list; the food has all of them
  #   exclude_allergens  - comma list; drops foods carrying any of them
  class FoodsQuery < ItemsQuery
    private

    def model
      Food
    end

    def filter(scope, filters)
      scope = contains_all(scope, :tags, filters[:tags]) if filters[:tags].present?
      allergens = list(filters[:exclude_allergens])
      return scope if allergens.empty?

      scope.where.not("COALESCE(foods.allergens, '{}') && ARRAY[?]::varchar[]", allergens)
    end
  end
end
