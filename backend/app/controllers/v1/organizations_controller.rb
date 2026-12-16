# frozen_string_literal: true

module V1
  # The current user's organizations (NUTRI-043).
  # GET /v1/organizations · GET /v1/organizations/:id · PATCH /v1/organizations/:id
  # Scope first (a non-member gets 404), then authorize (a member without
  # permission gets 403).
  class OrganizationsController < BaseController
    after_action :verify_authorized

    def index
      authorize Organization
      memberships = current_user.memberships.includes(:organization).order(:created_at)
      render json: memberships.map { |m| OrganizationSerializer.call(m.organization, role: m.role) }, status: :ok
    end

    def show
      authorize membership.organization
      render json: OrganizationSerializer.call(membership.organization, role: membership.role), status: :ok
    end

    def update
      organization = membership.organization
      authorize organization
      organization.update!(params.require(:organization).permit(:name))
      render json: OrganizationSerializer.call(organization, role: membership.role), status: :ok
    end

    private

    def membership
      @membership ||= current_user.memberships.includes(:organization).find_by!(organization_id: params[:id])
    end
  end
end
