# frozen_string_literal: true

module Backoffice
  module Panel
    # Batch AI images of the organization's library (NUTRI-058): the items of
    # the list's current filters that have no photo. Roles by Images::Access
    # (generate_ai; an assistant only gets drafts). See Backoffice::ItemImageBatchPages.
    class ItemImageBatchesController < BaseController
      include Backoffice::ItemImageBatchPages

      private

      def batch_actor
        panel_actor
      end

      def batch_area
        :panel
      end

      def batch_organization
        current_organization
      end

      # The same query as the list, so the batch covers what the list shows
      # (the organization's own items; the global ones are left out by the
      # service).
      # Wrapped in an id subquery: the recipes query selects extra columns.
      def batch_scope(model)
        query = kind == "recipe" ? ::Library::RecipesQuery : ::Library::ExercisesQuery
        list = query.new(organization: current_organization, user: panel_actor).call(query_filters)
        model.where(id: list.reselect(:id))
      end

      def batch_filters
        @batch_filters ||= params.permit(*filter_keys).to_h.symbolize_keys.compact_blank
      end

      def filter_keys
        kind == "recipe" ? LibraryRecipesController::FILTERS : LibraryExercisesController::FILTERS
      end

      def query_filters
        filters = batch_filters.dup
        filters.delete(:meal_type) if kind == "recipe" && !Meal::TYPES.include?(filters[:meal_type])
        filters
      end

      def authorize_batch
        authorize LibraryItemPolicy::Context.new(organization: current_organization), :index?
      end

      def audit_batch(record)
        audit_resource(record)
      end

      def skip_batch_audit
        skip_support_audit!
      end
    end
  end
end
