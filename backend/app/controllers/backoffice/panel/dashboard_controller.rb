# frozen_string_literal: true

module Backoffice
  module Panel
    # Coach home: GET /admin/panel. Placeholder shell until the dashboard
    # screen lands (NUTRI-073, task 4).
    class DashboardController < BaseController
      def show
        authorize current_organization, :index?, policy_class: CoachClientPolicy
      end
    end
  end
end
