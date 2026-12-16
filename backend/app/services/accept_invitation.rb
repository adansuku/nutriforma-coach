# frozen_string_literal: true

# Accepts a member invitation (NUTRI-043): the invited user joins the
# organization with the invitation's role and becomes a professional
# (`coach`) account. Raises ActiveRecord::RecordInvalid (→ 422) when the
# invitation is expired, revoked or already used, when it was sent to a
# different email, when the user is already a member, or when the user is
# an active client of that organization (NUTRI-044: a client can't also be
# a member of their coach's organization, mirroring AcceptClientInvitation).
class AcceptInvitation
  def initialize(user:, invitation:)
    @user = user
    @invitation = invitation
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
      @user.update!(role: "coach") unless @user.coach?
      membership
    end
  end

  private

  def organization
    @invitation.organization
  end

  def reject!(reason)
    @invitation.errors.add(:base, reason)
    raise ActiveRecord::RecordInvalid, @invitation
  end
end
