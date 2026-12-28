# frozen_string_literal: true

# Members list: visible to every member. Changing a role or removing a
# member: manage_members (owner only) in the permission matrix.
class MembershipPolicy < OrganizationScopedPolicy
  def index?
    member?
  end

  def update?
    can?(:manage_members)
  end

  def destroy?
    can?(:manage_members)
  end
end
