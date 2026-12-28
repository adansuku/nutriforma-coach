# frozen_string_literal: true

module Backoffice
  # Unknown URLs under /admin for staff and signed-out visitors (the latter are
  # sent to the login by BaseController). Any verb: nothing is changed, so
  # there is no CSRF token to verify.
  class ErrorsController < BaseController
    skip_forgery_protection

    def show
      render_not_found
    end
  end
end
