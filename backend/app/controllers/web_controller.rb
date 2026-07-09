# frozen_string_literal: true

# Full-stack base controller for the web admin (sessions, cookies, flash).
# The app is api_only, so admin/devise controllers inherit from here instead
# of the API-only ApplicationController.
class WebController < ActionController::Base
  protect_from_forgery with: :exception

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
end
