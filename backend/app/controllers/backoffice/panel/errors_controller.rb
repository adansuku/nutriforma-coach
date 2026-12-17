# frozen_string_literal: true

module Backoffice
  module Panel
    # Unknown URLs under /admin for coaches, and under /admin/panel for staff
    # in support mode (see Backoffice::PanelAudience). There is no record to
    # authorize.
    class ErrorsController < BaseController
      skip_forgery_protection

      def show
        skip_authorization
        render_not_found
      end
    end
  end
end
