# frozen_string_literal: true

module Backoffice
  # Base for the custom admin panel. Full-stack (sessions/flash via
  # WebController), uses the backoffice layout, requires a signed-in Admin.
  # Namespaced Backoffice (not Admin) to avoid clashing with the Admin model.
  class BaseController < WebController
    layout "backoffice"
    before_action :require_admin!

    helper_method :current_admin

    private

    def require_admin!
      redirect_to new_admin_session_path unless current_admin
    end

    def current_admin
      @current_admin ||= warden.authenticate(scope: :admin)
    end

    def warden
      request.env["warden"]
    end
  end
end
