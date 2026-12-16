# frozen_string_literal: true

# GET /v1/organizations[/:id] — any member; PATCH — owner only
# (configure_organization in the permission matrix).
class OrganizationPolicy < OrganizationScopedPolicy
  # Lists the user's own organizations: always scoped to their memberships.
  def index?
    user.present?
  end

  def show?
    member?
  end

  def update?
    can?(:configure_organization)
  end
end
