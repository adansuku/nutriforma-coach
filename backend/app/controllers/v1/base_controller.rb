# frozen_string_literal: true

module V1
  # Base for authenticated API endpoints. Requires a valid JWT.
  # Authenticates through warden's :jwt strategy directly, which is more
  # reliable than devise's generated helpers in an API-only app.
  class BaseController < ApplicationController
    before_action :authenticate_user!

    private

    def authenticate_user!
      return if current_user

      render json: { error: I18n.t("devise.failure.unauthenticated") }, status: :unauthorized
    end

    # 409 for plan generation of a client whose coach plans for them and
    # has not enabled the engine (NUTRI-044).
    def render_coach_managed_plans
      render json: { error: I18n.t("errors.coach_managed_plans") }, status: :conflict
    end

    def current_user
      @current_user ||= warden.authenticate(:jwt, scope: :user)
    end

    def warden
      request.env["warden"]
    end
  end
end
