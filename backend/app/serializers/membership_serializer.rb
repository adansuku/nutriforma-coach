# frozen_string_literal: true

# A member of an organization (docs/03-api → /organizations/:id/memberships).
class MembershipSerializer
  def self.call(membership)
    user = membership.user
    {
      id: membership.id,
      organization_id: membership.organization_id,
      role: membership.role,
      user: { id: user.id, name: user.name, email: user.email },
      created_at: membership.created_at.iso8601
    }
  end
end
