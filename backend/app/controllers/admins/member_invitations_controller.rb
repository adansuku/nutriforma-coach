# frozen_string_literal: true

module Admins
  # Public page of a member invitation (NUTRI-100), /admin/invitations/:token.
  # What it shows and allows depends on InvitationVisit. The invited email
  # always comes from the invitation, never from the params.
  class MemberInvitationsController < WebController
    include Backoffice::CoachSignIn

    STATUSES = { unknown: :not_found, expired: :gone, revoked: :gone, accepted: :gone }.freeze

    layout "backoffice_auth"
    before_action :load_visit

    def show
      render_page(STATUSES.fetch(@state, :ok))
    end

    # No account yet: create it and join.
    def register
      return render_retry unless %i[register sign_in].include?(@state)

      @form = AccountForm.new(account_params.merge(email: @invitation.email))
      user = @form.register(invitation_token: @invitation.token)
      return render_retry unless user

      join(user)
    end

    # Existing account: check the password, accept, then sign in.
    def login
      return render_retry unless %i[register sign_in].include?(@state)

      user = authenticated_invitee
      return wrong_password unless user

      accept_as(user) { join(user) }
    end

    # Already signed in with the invited email.
    def accept
      return render_retry unless @state == :accept

      accept_as(current_coach) { enter_panel }
    end

    # Signed in with another email: sign out and come back to the link.
    def switch_account
      if current_coach
        warden.logout(:coach)
        reset_session
      end
      redirect_to member_invitation_path(params[:token]), status: :see_other
    end

    private

    def load_visit
      @invitation = Invitation.find_by(token: params[:token])
      @visit = InvitationVisit.new(invitation: @invitation, viewer: current_coach)
      @state = @visit.state
      # «Aceptar» may come without any field: nothing to expect there.
      @form = AccountForm.new(consent: lenient_params(:invitation, :consent)[:consent])
    end

    def account_params
      params.expect(invitation: %i[name password consent])
    end

    # Same checks as Devise's database strategy.
    def authenticated_invitee
      user = @visit.invitee
      return unless user

      password = params.expect(invitation: %i[password])[:password].to_s
      user if user.valid_for_authentication? { CurrentPassword.matches?(user, password) }
    end

    def accept_as(user)
      return consent_missing if @visit.asks_for_consent? && !@form.consent

      consented_at = Time.current if @form.consent
      AcceptInvitation.new(user: user, invitation: @invitation, consented_at: consented_at).call
      yield
    rescue ActiveRecord::RecordInvalid => e
      # The invitation changed since the page was loaded.
      e.record.errors.full_messages.each { |message| @form.errors.add(:base, message) }
      @state = @visit.state
      render_retry
    end

    def join(user)
      start_coach_session(user)
      enter_panel
    end

    def enter_panel
      session[Backoffice::Panel::BaseController::SESSION_ORGANIZATION_KEY] = @invitation.organization_id
      redirect_to backoffice_panel_root_path, status: :see_other,
                                              notice: t("backoffice.auth.invitation.joined",
                                                        organization: @invitation.organization.name)
    end

    def wrong_password
      @form.errors.add(:password, t("backoffice.auth.invitation.wrong_password"))
      render_retry
    end

    def consent_missing
      @form.errors.add(:consent, :accepted)
      render_retry
    end

    # A refused or failed POST: 404/410 for an unusable link, else 422.
    def render_retry
      render_page(STATUSES.fetch(@state, :unprocessable_content))
    end

    def render_page(status)
      render :show, status: status
    end
  end
end
