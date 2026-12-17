# frozen_string_literal: true

module V1
  # The coach's home (NUTRI-050): counts, recent check-ins, skipped
  # sessions and alerts over the clients in the user's view_clients reach.
  # GET /v1/organizations/:organization_id/dashboard
  class OrganizationDashboardsController < BaseController
    after_action :verify_authorized

    def show
      authorize organization, :index?, policy_class: CoachClientPolicy
      query = CoachDashboardQuery.new(links: policy_scope(organization.coach_clients), today: Time.zone.today)
      render json: CoachDashboardSerializer.call(organization, query), status: :ok
    end

    private

    # Only organizations the user belongs to: anything else is 404.
    def organization
      @organization ||= current_user.organizations.find(params[:organization_id])
    end
  end
end
