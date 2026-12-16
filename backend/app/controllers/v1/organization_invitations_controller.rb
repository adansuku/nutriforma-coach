# frozen_string_literal: true

module V1
  # Member invitations of an organization, owner only (NUTRI-043).
  # GET|POST /v1/organizations/:organization_id/invitations
  # DELETE /v1/organizations/:organization_id/invitations/:id (revoke)
  class OrganizationInvitationsController < BaseController
    after_action :verify_authorized
    # Accept a flat `{ email, role }` body too (the controller name doesn't
    # match a model, so Rails wouldn't infer the wrapper key).
    wrap_parameters :invitation, include: %i[email role]

    def index
      authorize organization, :index?, policy_class: InvitationPolicy
      invitations = organization.invitations.pending.order(:created_at)
      render json: invitations.map { |i| InvitationSerializer.call(i) }, status: :ok
    end

    def create
      authorize organization, :create?, policy_class: InvitationPolicy
      # Plain values, never mass-assigned: Invitation validates the role
      # against Invitation::ROLES (coach | assistant).
      attrs = params.require(:invitation)
      invitation = InviteMember.new(
        organization: organization, invited_by: current_user, email: attrs[:email].to_s, role: attrs[:role].to_s
      ).call
      render json: InvitationSerializer.call(invitation), status: :created
    end

    def destroy
      invitation = organization.invitations.find(params[:id])
      authorize invitation
      invitation.revoke!
      head :no_content
    end

    private

    # Only organizations the user belongs to: anything else is 404.
    def organization
      @organization ||= current_user.organizations.find(params[:organization_id])
    end
  end
end
