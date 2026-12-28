# frozen_string_literal: true

module V1
  # Members of an organization (NUTRI-043).
  # GET /v1/organizations/:organization_id/memberships — any member
  # PATCH|DELETE /v1/organizations/:organization_id/memberships/:id — owner only
  class MembershipsController < BaseController
    after_action :verify_authorized

    def index
      authorize organization, :index?, policy_class: MembershipPolicy
      memberships = organization.memberships.includes(:user).order(:created_at)
      render json: memberships.map { |m| MembershipSerializer.call(m) }, status: :ok
    end

    def update
      authorize member
      ManageMembership.new(member).change_role!(params.require(:membership).require(:role))
      render json: MembershipSerializer.call(member), status: :ok
    end

    def destroy
      authorize member
      ManageMembership.new(member).remove!
      head :no_content
    end

    private

    # Only organizations the user belongs to: anything else is 404.
    def organization
      @organization ||= current_user.organizations.find(params[:organization_id])
    end

    # A membership id from another organization is 404 as well.
    def member
      @member ||= organization.memberships.find(params[:id])
    end
  end
end
