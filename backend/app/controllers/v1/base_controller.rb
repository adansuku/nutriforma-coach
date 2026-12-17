# frozen_string_literal: true

module V1
  # Base for authenticated API endpoints. Requires a valid JWT.
  # Authenticates through warden's :jwt strategy directly, which is more
  # reliable than devise's generated helpers in an API-only app.
  class BaseController < ApplicationController
    before_action :authenticate_user!
    around_action :use_request_time_zone

    # IANA zone of the device (NUTRI-023), e.g. "Europe/Madrid". Defines
    # "today" for plan calendars and starts_on of generated plans.
    TIME_ZONE_HEADER = "X-Time-Zone"

    private

    # A missing or unknown zone falls back to the app zone, never an error:
    # a client with an odd clock must still get its plan.
    def use_request_time_zone(&)
      Time.use_zone(request_time_zone, &)
    end

    def request_time_zone
      ActiveSupport::TimeZone[request.headers[TIME_ZONE_HEADER].to_s] || Time.zone_default
    end

    def authenticate_user!
      return if current_user

      render json: { error: I18n.t("devise.failure.unauthenticated") }, status: :unauthorized
    end

    # 409 for plan generation of a client whose coach plans for them and
    # has not enabled the engine (NUTRI-044).
    def render_coach_managed_plans
      render json: { error: I18n.t("errors.coach_managed_plans") }, status: :conflict
    end

    # 409 too when the week asked for holds a plan a coach wrote (NUTRI-048):
    # the engine never overwrites it.
    def render_coach_plan_protected(error)
      render json: { error: error.message }, status: :conflict
    end

    def current_user
      @current_user ||= warden.authenticate(:jwt, scope: :user)
    end

    def warden
      request.env["warden"]
    end
  end
end
