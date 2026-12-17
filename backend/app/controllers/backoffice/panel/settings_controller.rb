# frozen_string_literal: true

module Backoffice
  module Panel
    # Organization settings and members: GET /admin/panel/settings. Every
    # member sees the team; only the owner gets the forms (role, remove,
    # invitations) — see SettingsScreen.
    class SettingsController < BaseController
      include SettingsScreen

      def show
        authorize current_organization, :index?, policy_class: MembershipPolicy
        render_settings_screen
      end
    end
  end
end
