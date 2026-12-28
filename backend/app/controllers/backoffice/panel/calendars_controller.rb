# frozen_string_literal: true

module Backoffice
  module Panel
    # The «Calendario» section of the coach nav (NUTRI-053): pick a client to
    # open their calendar. Only active links in the user's reach
    # (CoachClientPolicy::Scope), searchable like the clients list.
    #   GET /admin/panel/calendar
    class CalendarsController < BaseController
      def index
        authorize current_organization, :index?, policy_class: CoachClientPolicy
        @search = params[:q].to_s.strip
        links = policy_scope(current_organization.coach_clients)
        @clients = CoachClientsQuery.new(links).call(statuses: %w[active], search: @search).to_a
        @has_clients = @clients.any? || links.active.exists?
        render layout: "turbo_rails/frame" if turbo_frame_request?
      end
    end
  end
end
