# frozen_string_literal: true

module Backoffice
  module Panel
    # Coach home (NUTRI-073): GET /admin/panel. The same data as the API's
    # GET /v1/organizations/:id/dashboard (CoachDashboardQuery, NUTRI-050)
    # over the clients in the user's view_clients reach.
    class DashboardController < BaseController
      def show
        authorize current_organization, :index?, policy_class: CoachClientPolicy
        query = CoachDashboardQuery.new(links: policy_scope(current_organization.coach_clients),
                                        today: Time.zone.today)
        @counts = query.counts
        @active_links = query.active_links
        @pending_checkins = query.pending_checkins
        @skipped_sessions = query.skipped_sessions
        @alerts = query.alerts
      end
    end
  end
end
