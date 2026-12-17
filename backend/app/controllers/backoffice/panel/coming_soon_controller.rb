# frozen_string_literal: true

module Backoffice
  module Panel
    # Sections of the coach nav not built yet: GET /admin/panel/:section
    # (the route constrains :section to calendar, library, blocks, messages, ai).
    class ComingSoonController < BaseController
      def show
        authorize current_organization, :show?
        @section = params[:section]
      end
    end
  end
end
