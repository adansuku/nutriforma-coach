# frozen_string_literal: true

module Backoffice
  # Base for the custom admin panel. Full-stack (sessions/flash via
  # WebController), uses the backoffice layout, requires a signed-in Admin.
  # Namespaced Backoffice (not Admin) to avoid clashing with the Admin model.
  class BaseController < WebController
    include Pundit::Authorization
    include Backoffice::NotFoundPage

    layout "backoffice"
    before_action :require_admin!
    rescue_from Pundit::NotAuthorizedError, with: :forbidden

    helper_method :current_admin, :pending_ai_count, :backoffice_area

    private

    # A coach never sees staff screens: their place is the coach panel.
    def require_admin!
      return if current_admin

      redirect_to current_coach ? backoffice_panel_root_path : new_admin_session_path
    end

    # Which side of the shared backoffice layout is rendering (nav, menu).
    def backoffice_area
      :staff
    end

    def current_admin
      @current_admin ||= warden.authenticate(scope: :admin)
    end

    # Queue of AI-generated drafts waiting for a human. Shown in the rail.
    def pending_ai_count
      @pending_ai_count ||= Recipe.global.where.not(ai_origin: nil).draft.count +
                            Exercise.global.where.not(ai_origin: nil).draft.count
    end

    def warden
      request.env["warden"]
    end

    # Pundit calls `current_user` by default; the backoffice's authenticated
    # principal is an Admin, exposed as `current_admin`.
    def pundit_user
      current_admin
    end

    def forbidden
      redirect_back fallback_location: "/admin", alert: I18n.t("errors.not_authorized")
    end
  end
end
