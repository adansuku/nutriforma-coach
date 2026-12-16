# frozen_string_literal: true

module V1
  # Clients of an organization (NUTRI-044), per CoachClientPolicy.
  # GET|POST /v1/organizations/:organization_id/clients
  # GET|PATCH /v1/organizations/:organization_id/clients/:id
  # POST /v1/organizations/:organization_id/clients/:id/archive
  # PUT|DELETE /v1/organizations/:organization_id/clients/:id/assistants/:user_id
  class OrganizationClientsController < BaseController
    after_action :verify_authorized
    # Accept flat bodies (the controller name doesn't match a model).
    wrap_parameters :client, include: %i[email coach_id engine_plans]

    def index
      authorize organization, :index?, policy_class: CoachClientPolicy
      render json: scoped_clients.where(status: CoachClient.statuses_from_param(params[:status])).order(created_at: :desc)
                                 .map { |link| CoachClientSerializer.call(link) }, status: :ok
    end

    def show
      authorize coach_client
      render_client
    end

    def create
      authorize organization, :create?, policy_class: CoachClientPolicy
      coach_id = client_params[:coach_id].presence&.to_s
      if coach_id && coach_id != current_user.id
        authorize organization, :invite_for_another_coach?, policy_class: CoachClientPolicy
      end
      link = InviteClient.new(organization: organization, invited_by: current_user,
                              email: client_params[:email]&.to_s, coach_id: coach_id).call
      render json: CoachClientSerializer.call(link), status: :created
    end

    def update
      authorize coach_client
      # A missing or null value keeps the current one, so only a value is a
      # reassignment (owner only).
      authorize coach_client, :reassign? unless client_params[:coach_id].nil?
      ManageCoachClient.new(coach_client).update!(coach_id: client_params[:coach_id]&.to_s,
                                                  engine_plans: client_params[:engine_plans])
      render_client
    end

    def archive
      authorize coach_client
      ManageCoachClient.new(coach_client).archive!
      render_client
    end

    def add_assistant
      authorize coach_client, :manage_assistants?
      ManageCoachClient.new(coach_client).add_assistant!(params[:user_id])
      render_client
    end

    def remove_assistant
      authorize coach_client, :manage_assistants?
      ManageCoachClient.new(coach_client).remove_assistant!(params[:user_id])
      render_client
    end

    private

    # Only organizations the user belongs to: anything else is 404.
    def organization
      @organization ||= current_user.organizations.find(params[:organization_id])
    end

    def scoped_clients
      policy_scope(organization.coach_clients).includes(:coach, :client, :coach_client_assistants)
    end

    # A client out of the user's reach (another coach's, another org's) is 404.
    def coach_client
      @coach_client ||= scoped_clients.find(params[:id])
    end

    def render_client
      render json: CoachClientSerializer.call(coach_client.reload), status: :ok
    end

    # Flat or wrapped body; anything that isn't an object counts as empty.
    def client_params
      value = params[:client]
      value.is_a?(ActionController::Parameters) ? value : ActionController::Parameters.new
    end
  end
end
