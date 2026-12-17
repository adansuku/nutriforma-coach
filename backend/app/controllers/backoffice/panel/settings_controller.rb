# frozen_string_literal: true

module Backoffice
  module Panel
    # Organization settings and members: GET /admin/panel/settings.
    # Placeholder until the settings screen lands (NUTRI-073, task 6).
    class SettingsController < BaseController
      def show
        authorize current_organization, :index?, policy_class: MembershipPolicy
      end
    end
  end
end
