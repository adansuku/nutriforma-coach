# frozen_string_literal: true

module V1
  # A client's file for the coach (NUTRI-050): the link, profile, goals,
  # injuries, last check-ins, progress and current plans. Scope first: a
  # client out of the user's view_clients reach (another coach's, an
  # unassigned assistant, another organization) is 404; then
  # CoachClientPolicy#overview? (view_client_data) decides.
  # GET /v1/organizations/:organization_id/clients/:client_id/overview
  class ClientOverviewsController < BaseController
    after_action :verify_authorized

    def show
      authorize coach_client, :overview?
      query = ClientOverviewQuery.new(coach_client, today: Time.zone.today)
      render json: ClientOverviewSerializer.call(coach_client, query), status: :ok
    end

    private

    def organization
      @organization ||= current_user.organizations.find(params[:organization_id])
    end

    def coach_client
      @coach_client ||= policy_scope(organization.coach_clients)
                        .includes(:coach, :client, :coach_client_assistants).find(params[:client_id])
    end
  end
end
