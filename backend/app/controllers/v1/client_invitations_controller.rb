# frozen_string_literal: true

module V1
  # Client invitations by code (NUTRI-044). The code is case-insensitive.
  # GET /v1/client-invitations/:code — public preview (404 if unknown); a valid
  #   token only adds `viewer_relation` (NUTRI-105)
  # POST /v1/client-invitations/:code/accept — the user becomes the client
  class ClientInvitationsController < BaseController
    skip_before_action :authenticate_user!, only: :show
    after_action :verify_authorized

    def show
      authorize coach_client, :preview?
      render json: CoachClientSerializer.preview(coach_client, viewer: current_user), status: :ok
    end

    def accept
      authorize coach_client
      link = AcceptClientInvitation.new(user: current_user, coach_client: coach_client).call
      render json: { coach: CoachClientSerializer.for_client(link) }, status: :created
    end

    private

    def coach_client
      @coach_client ||= CoachClient.includes(:coach, :organization).find_by!(code: params[:code].to_s.upcase)
    end
  end
end
