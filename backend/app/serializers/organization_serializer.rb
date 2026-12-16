# frozen_string_literal: true

# Organization as seen by one of its members (docs/03-api → /organizations).
# `role` is the requesting user's membership role in it.
class OrganizationSerializer
  def self.call(organization, role:)
    {
      id: organization.id,
      name: organization.name,
      role: role,
      created_at: organization.created_at.iso8601
    }
  end
end
