# frozen_string_literal: true

# Full-stack base controller for the web admin (sessions, cookies, flash).
# The app is api_only, so admin/devise controllers inherit from here instead
# of the API-only ApplicationController.
class WebController < ActionController::Base
  protect_from_forgery with: :exception

  layout :layout_by_resource

  # After an admin signs in, land on the custom admin panel.
  def after_sign_in_path_for(resource)
    return "/admin" if resource.is_a?(Admin)

    super
  end

  # After sign-out, go back to the admin login.
  def after_sign_out_path_for(resource_or_scope)
    return new_admin_session_path if resource_or_scope == :admin

    super
  end

  private

  # Organization member signed in to the web backoffice (NUTRI-073). Lives in
  # the Warden scope `:coach` (config/initializers/warden_coach_scope.rb),
  # which is read, never authenticated: only Admins::SessionsController sets it.
  def current_coach
    return @current_coach if defined?(@current_coach)

    @current_coach = request.env["warden"]&.user(:coach)
  end

  # Scalar fields of the form object `key`. For public pages where a missing or
  # malformed one (a string, a list) counts as empty instead of a 400.
  def lenient_params(key, *fields)
    object = params[key]
    object.is_a?(ActionController::Parameters) ? object.permit(*fields) : {}
  end

  # Logged-out admin screens (sign in, forgot/reset password) use the
  # backoffice look without the rail (NUTRI-069). Users' Devise controllers
  # under /v1/auth also inherit from here but only render JSON, so they keep
  # Rails' default lookup.
  def layout_by_resource
    return "backoffice_auth" if devise_controller? && resource_name == :admin

    nil
  end
end
