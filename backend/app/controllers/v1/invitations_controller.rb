# frozen_string_literal: true

module V1
  # Invitations by token (NUTRI-043).
  # GET /v1/invitations/:token — public preview (404 if the token is unknown)
  # POST /v1/invitations/:token/accept — the authenticated invitee joins
  class InvitationsController < BaseController
    skip_before_action :authenticate_user!, only: :show
    after_action :verify_authorized

    def show
      authorize invitation, :preview?
      render json: InvitationSerializer.preview(invitation), status: :ok
    end

    def accept
      authorize invitation
      membership = AcceptInvitation.new(user: current_user, invitation: invitation).call
      render json: {
        membership: MembershipSerializer.call(membership),
        organization: OrganizationSerializer.call(membership.organization, role: membership.role)
      }, status: :created
    end

    private

    def invitation
      @invitation ||= Invitation.includes(:organization).find_by!(token: params[:token])
    end
  end
end
