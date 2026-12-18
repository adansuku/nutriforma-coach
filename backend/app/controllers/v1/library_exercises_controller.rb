# frozen_string_literal: true

module V1
  # An organization's library of exercises (NUTRI-045). Flow in
  # LibraryItemsController; contract in docs/03-api → Library.
  class LibraryExercisesController < LibraryItemsController
    PERMITTED = [ :name, :type, :muscle_group, :equipment, :sport, :level, :video_url, :instructions, :image_url,
                  :image_credit, :status, { metrics: [] } ].freeze
    FILTERS = ::Library::ExercisesQuery::EXACT_FILTERS
    # Accept flat bodies (the controller name doesn't match a model).
    wrap_parameters :item, include: %i[name type muscle_group equipment sport level metrics video_url instructions
                                       image_url image_credit status]

    private

    def model
      Exercise
    end

    def query_class
      ::Library::ExercisesQuery
    end
  end
end
