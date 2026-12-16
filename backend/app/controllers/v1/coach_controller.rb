# frozen_string_literal: true

module V1
  # The authenticated user's coach, as a client (NUTRI-044).
  # GET /v1/coach — active link (or null) + invitations sent to my email
  # DELETE /v1/coach — unlink (archives the active link); 404 without one
  class CoachController < BaseController
    after_action :verify_authorized

    def show
      authorize current_user, :show?, policy_class: CoachPolicy
      render json: {
        coach: CoachClientSerializer.for_client(current_user.active_coach_link),
        pending_invitations: pending_invitations.map { |link| CoachClientSerializer.pending_invitation(link) }
      }, status: :ok
    end

    def destroy
      link = current_user.active_coach_link or raise ActiveRecord::RecordNotFound
      authorize link, :unlink?
      ManageCoachClient.new(link).archive!
      head :no_content
    end

    private

    def pending_invitations
      CoachClient.pending.where(email: current_user.email.downcase)
                 .includes(:coach, :organization).order(:created_at)
    end
  end
end
