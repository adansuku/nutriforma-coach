# frozen_string_literal: true

# Image styles of an organization (NUTRI-057). The `configure_organization`
# cell of Organizations::PermissionMatrix decides who manages them and
# launches their previews (owner; staff in support mode act as owner through
# SupportActor). `record` is the Organization for index/create and the
# ImageStyle otherwise; controllers scope first (Scope), so another
# organization's style is 404 before reaching show?.
#
# Global styles (organization_id NULL) are never allowed here: an owner only
# reads the active global ones (ImageStyle.effective_for / .global.active),
# and staff manage them in the backoffice behind its own authentication.
class ImageStylePolicy < OrganizationScopedPolicy
  def index?
    can?(:configure_organization)
  end

  def create?
    can?(:configure_organization)
  end

  def show?
    own_style? && can?(:configure_organization)
  end

  def update?
    show?
  end

  def destroy?
    show?
  end

  # Launch a preview of the style (and read its previews).
  def preview?
    show?
  end

  # The styles of the organizations where the actor may configure.
  class Scope < Scope
    def resolve
      ids = user.organization_roles.filter_map do |organization_id, role|
        organization_id if Organizations::PermissionMatrix.allowed?(role, :configure_organization)
      end
      scope.where(organization_id: ids)
    end
  end

  private

  def own_style?
    record.is_a?(ImageStyle) && record.organization_id.present?
  end
end
