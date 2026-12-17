# frozen_string_literal: true

module Backoffice
  module Panel
    # Search results of the recipe form's food picker (NUTRI-052), rendered on
    # the server into a Turbo Frame (at most LIMIT results):
    #   GET /admin/panel/library/recipes/picker/foods?q=
    #       the organization's food library (published global + own, the same
    #       reach Library::ReplaceIngredients accepts).
    # Every result carries a <template> with the ingredient row to insert.
    class RecipeFoodPickersController < BaseController
      LIMIT = 30

      layout false

      def foods
        authorize LibraryItemPolicy::Context.new(organization: current_organization), :index?
        @query = params[:q].to_s.strip
        @foods = ::Library::FoodsQuery.new(organization: current_organization, user: current_coach)
                                      .call(q: @query).limit(LIMIT).to_a
      end
    end
  end
end
