# frozen_string_literal: true

module Backoffice
  # Coach organizations for staff support (NUTRI-043): read-only list with
  # name search, and the detail with members and pending invitations.
  class OrganizationsController < BaseController
    def index
      @term = params[:q].to_s.strip
      @organizations = BackofficeOrganizationsQuery.new.call(term: @term)
    end

    def show
      @organization = Organization.find(params[:id])
      @memberships = @organization.memberships.includes(:user).order(:created_at)
      @invitations = @organization.invitations.pending.includes(:invited_by).order(:created_at)
    end
  end
end
