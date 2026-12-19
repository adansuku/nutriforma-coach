# frozen_string_literal: true

module Backoffice
  # Batch AI images of the global catalog (NUTRI-058), for staff: the items
  # of the list's current `filter` that have no photo. See
  # Backoffice::ItemImageBatchPages.
  class ItemImageBatchesController < BaseController
    include Backoffice::ItemImageBatchPages

    private

    def batch_actor
      current_admin
    end

    def batch_area
      :staff
    end

    def batch_organization
      nil
    end

    # The catalog lists' filter: a status, a sport (exercises) or a tag (recipes).
    def batch_scope(model)
      scope = model.global
      case batch_filters[:filter]
      when "published" then scope.published
      when "draft" then scope.draft
      when *Sport.keys
        model == Exercise ? scope.where(sport: Sport.content_keys(batch_filters[:filter])) : scope
      when "fermented", "high_fiber", "prebiotic"
        model == Recipe ? scope.where("tags @> ARRAY[?]::varchar[]", [ batch_filters[:filter] ]) : scope
      else scope
      end
    end

    def batch_filters
      @batch_filters ||= params.permit(:filter).to_h.symbolize_keys.compact_blank
    end
  end
end
