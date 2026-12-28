# frozen_string_literal: true

# Base for policies of resources that live inside an organization
# (NUTRI-043). Resolves the current user's role in that organization (a
# User's membership, or the staff's SupportActor in support mode, NUTRI-075)
# and asks Organizations::PermissionMatrix — the single place
# where "who can do what" is defined. A non-member has no role, so every
# check is false; controllers still scope first so a non-member gets 404
# before reaching the policy (context/decisions/pundit-scope-first-then-authorize.md).
#
# `record` may be the resource itself or, for collection actions (index,
# create), the Organization it belongs to.
class OrganizationScopedPolicy < ApplicationPolicy
  private

  def organization
    record.is_a?(Organization) ? record : record.organization
  end

  def member_role
    return @member_role if defined?(@member_role)

    @member_role = user&.role_in(organization)
  end

  def member?
    member_role.present?
  end

  def can?(action)
    Organizations::PermissionMatrix.allowed?(member_role, action)
  end
end
