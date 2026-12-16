# frozen_string_literal: true

# Invites someone to join an organization as coach or assistant (NUTRI-043).
# One pending invitation per organization and email: re-inviting revokes the
# previous pending one. The token is returned to the caller (the owner);
# sending it by email is a later ticket. Raises ActiveRecord::RecordInvalid
# (→ 422) on an invalid email/role or when the email is already a member.
class InviteMember
  def initialize(organization:, invited_by:, email:, role:)
    @organization = organization
    @invited_by = invited_by
    @email = email
    @role = role
  end

  def call
    ActiveRecord::Base.transaction do
      @organization.lock!
      invitation = Invitation.new(organization: @organization, invited_by: @invited_by, email: @email, role: @role)
      invitation.validate!
      reject_member!(invitation)
      revoke_previous!(invitation.email)
      invitation.save!
      invitation
    end
  end

  private

  def reject_member!(invitation)
    return unless @organization.users.exists?(email: invitation.email)

    invitation.errors.add(:email, :already_member)
    raise ActiveRecord::RecordInvalid, invitation
  end

  def revoke_previous!(email)
    now = Time.current
    @organization.invitations.pending.where(email: email).update_all(revoked_at: now, updated_at: now)
  end
end
