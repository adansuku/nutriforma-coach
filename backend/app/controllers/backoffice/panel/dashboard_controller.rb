# frozen_string_literal: true

module Backoffice
  module Panel
    # Coach home (NUTRI-073): GET /admin/panel. CoachDashboardQuery (NUTRI-050)
    # over the clients in the user's view_clients reach.
    class DashboardController < BaseController
      def show
        authorize current_organization, :index?, policy_class: CoachClientPolicy
        links = policy_scope(current_organization.coach_clients)
        query = CoachDashboardQuery.new(links: links, today: Time.zone.today)
        @counts = query.counts
        @active_links = query.active_links
        # NUTRI-061: pending reviews first (whatever their age), then the recent
        # check-ins that never had one. Decided ones drop off the list.
        @pending_reviews = CheckinInboxQuery.new(coach_links: links).pending.to_a
        recent = query.pending_checkins.to_a
        reviewed = CheckinReview.where(checkin_id: recent.map(&:id),
                                       coach_client_id: @active_links.values.map(&:id)).pluck(:checkin_id).to_set
        @unreviewed_checkins = recent.reject { |checkin| reviewed.include?(checkin.id) }
        @skipped_sessions = query.skipped_sessions
        @alerts = query.alerts
      end
    end
  end
end
