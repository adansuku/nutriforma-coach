# frozen_string_literal: true

# Member invitations (docs/03-api → /organizations/:id/invitations,
# /invitations/:token). `call` is for the organization's owner and includes
# the token (there is no invitation email yet); `preview` is the public view
# of whoever holds the token and never repeats it.
class InvitationSerializer
  def self.call(invitation)
    {
      id: invitation.id,
      organization_id: invitation.organization_id,
      email: invitation.email,
      role: invitation.role,
      status: invitation.status,
      token: invitation.token,
      expires_at: invitation.expires_at.iso8601,
      invited_by_id: invitation.invited_by_id,
      created_at: invitation.created_at.iso8601
    }
  end

  def self.preview(invitation)
    {
      organization_name: invitation.organization.name,
      role: invitation.role,
      email: invitation.email,
      status: invitation.status,
      expires_at: invitation.expires_at.iso8601
    }
  end
end
