# frozen_string_literal: true

# Full-stack base controller for the web admin (sessions, cookies, flash).
# The app is api_only, so admin/devise controllers inherit from here instead
# of the API-only ApplicationController.
class WebController < ActionController::Base
  protect_from_forgery with: :exception
end
