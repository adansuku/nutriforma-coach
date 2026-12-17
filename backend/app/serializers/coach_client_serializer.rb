# frozen_string_literal: true

# Coach <-> client links (NUTRI-044, docs/03-api → /organizations/:id/clients,
# /coach, /client-invitations/:code).
# - `call`: the organization side (owner/coach/assistant). The code and link
#   only while the invitation is open.
# - `for_client`: the client's "my coach" object, shared by /users/me,
#   /auth/*, GET /coach and the acceptance response.
# - `pending_invitation` / `preview`: what the invitee sees of an invitation.
# - `client_name`: the client's display name in the coach panel.
class CoachClientSerializer
  def self.call(link)
    open = link.invited?
    {
      id: link.id,
      organization_id: link.organization_id,
      status: link.status,
      coach: person(link.coach),
      client: link.client && person(link.client),
      email: link.email,
      code: open ? link.code : nil,
      invite_url: open ? link.invite_url : nil,
      expires_at: open ? link.expires_at.iso8601 : nil,
      expired: link.expired?,
      engine_plans: link.engine_plans,
      assistant_ids: link.coach_client_assistants.map(&:assistant_id),
      accepted_at: link.accepted_at&.iso8601,
      archived_at: link.archived_at&.iso8601,
      created_at: link.created_at.iso8601
    }
  end

  def self.for_client(link)
    return nil unless link

    {
      id: link.id,
      coach_name: link.coach.name,
      organization_name: link.organization.name,
      engine_plans: link.engine_plans,
      since: link.accepted_at&.iso8601
    }
  end

  def self.pending_invitation(link)
    {
      code: link.code,
      coach_name: link.coach.name,
      organization_name: link.organization.name,
      expires_at: link.expires_at.iso8601
    }
  end

  # `viewer` is nil on anonymous requests (NUTRI-105).
  def self.preview(link, viewer: nil)
    {
      coach_name: link.coach.name,
      organization_name: link.organization.name,
      email: link.email,
      status: link.display_status,
      expires_at: link.expires_at.iso8601,
      viewer_relation: link.viewer_relation(viewer)
    }
  end

  # Name the coach sees (NUTRI-050): the client's name, else their email,
  # else the invitation email, else nil.
  def self.client_name(link)
    link.client&.name.presence || link.client&.email || link.email
  end

  def self.person(user)
    { id: user.id, name: user.name, email: user.email }
  end
  private_class_method :person
end
