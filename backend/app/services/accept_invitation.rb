# frozen_string_literal: true

# Accepts a member invitation (NUTRI-043): the invited user joins the
# organization with the invitation's role and becomes a professional
# (`coach`) account. Raises ActiveRecord::RecordInvalid (→ 422) when the
# invitation is expired, revoked or already used, when it was sent to a
# different email, when the user is already a member, or when the user is
# an active client of that organization (NUTRI-044: a client can't also be
# a member of their coach's organization, mirroring AcceptClientInvitation).
#
# `consented_at` (NUTRI-103): when the user accepted the privacy policy along
# with the invitation. Saved only if the account had no date; never overwritten.
class AcceptInvitation
  def initialize(user:, invitation:, consented_at: nil)
    @user = user
    @invitation = invitation
    @consented_at = consented_at
  end

  # Returns the new Membership.
  def call
    ActiveRecord::Base.transaction do
      @invitation.lock!
      @invitation.ensure_pending!
      reject!(:email_mismatch) unless @invitation.email.casecmp?(@user.email)
      reject!(:already_member) if organization.memberships.exists?(user_id: @user.id)
      reject!(:active_client) if organization.coach_clients.active.exists?(client_id: @user.id)

      membership = organization.memberships.create!(user: @user, role: @invitation.role)
      @invitation.update!(accepted_at: Time.current, accepted_by: @user)
      update_user!
      membership
    end
  end

  private

  def update_user!
    @user.role = "coach"
    @user.consented_at ||= @consented_at
    @user.save! if @user.changed?
  end

  def organization
    @invitation.organization
  end

  def reject!(reason)
    @invitation.errors.add(:base, reason)
    raise ActiveRecord::RecordInvalid, @invitation
  end
end
