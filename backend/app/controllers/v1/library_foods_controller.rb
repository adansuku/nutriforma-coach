# frozen_string_literal: true

module V1
  # An organization's library of foods (NUTRI-045). `source` is always "own".
  # Flow in LibraryItemsController; contract in docs/03-api → Library.
  class LibraryFoodsController < LibraryItemsController
    PERMITTED = [ :name, :kcal_100g, :protein_100g, :carbs_100g, :fat_100g, :fiber_100g, :household_unit,
                  :status, { allergens: [], tags: [] } ].freeze
    FILTERS = %i[tags exclude_allergens].freeze
    # Accept flat bodies (the controller name doesn't match a model).
    wrap_parameters :item, include: %i[name kcal_100g protein_100g carbs_100g fat_100g fiber_100g allergens
                                       tags household_unit status]

    private

    def model
      Food
    end

    def query_class
      ::Library::FoodsQuery
    end
  end
end
