# frozen_string_literal: true

# Plain serializer matching the API contract shape for a user
# (docs/03-api → /users/me, /auth/*). `role` and `memberships` come from the
# coach platform (NUTRI-043); an athlete has an empty memberships list.
class UserSerializer
  def self.call(user)
    {
      id: user.id,
      email: user.email,
      name: user.name,
      role: user.role,
      subscription: user.subscription,
      memberships: memberships(user),
      created_at: user.created_at.iso8601
    }
  end

  def self.memberships(user)
    user.memberships.includes(:organization).order(:created_at).map do |membership|
      {
        id: membership.id,
        organization_id: membership.organization_id,
        organization_name: membership.organization.name,
        role: membership.role
      }
    end
  end
  private_class_method :memberships
end
