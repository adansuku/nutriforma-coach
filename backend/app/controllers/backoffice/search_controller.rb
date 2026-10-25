# frozen_string_literal: true

module Backoffice
  # Global header search across the catalog and users. See
  # context/changes/active/NUTRI-020 and BackofficeSearchQuery.
  class SearchController < BaseController
    def index
      @term = params[:q].to_s.strip
      @results = BackofficeSearchQuery.new.call(@term)
    end
  end
end
