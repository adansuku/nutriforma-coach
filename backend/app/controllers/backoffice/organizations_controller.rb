# frozen_string_literal: true

module Backoffice
  # Coach organizations for staff support (NUTRI-043): read-only list with
  # name search, and the detail with members and pending invitations. Both
  # open the organization's panel in support mode, and the detail lists the
  # staff's latest support activity there (NUTRI-075).
  class OrganizationsController < BaseController
    SUPPORT_EVENTS_LIMIT = 20

    def index
      @term = params[:q].to_s.strip
      @organizations = BackofficeOrganizationsQuery.new.call(term: @term)
    end

    def show
      @organization = Organization.find(params[:id])
      @memberships = @organization.memberships.includes(:user).order(:created_at)
      @invitations = @organization.invitations.pending.includes(:invited_by).order(:created_at)
      @support_events = @organization.support_events.includes(:admin).recent.limit(SUPPORT_EVENTS_LIMIT)
    end
  end
end
