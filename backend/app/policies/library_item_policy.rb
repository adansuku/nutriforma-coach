# frozen_string_literal: true

# An organization's library (NUTRI-045): exercises, recipes and foods, both
# the organization's private items and the global catalog it sees. Every
# rule is a cell of Organizations::PermissionMatrix:
#   read / favorite  → any member
#   edit_library     → create and edit (assistant :draft → only drafts)
#   publish_library  → change `status` and delete (owner all, coach :own =
#                      items they created; an item without creator → owner)
# Global items are visible (when published) but read-only.
#
# The record is always a Context: the organization whose library is browsed
# (global items have none of their own), the item (nil for index/create) and
# the `status` the request asks for (nil when the body doesn't send one).
# Controllers look the item up in `Model.library_for(organization)` first, so
# anything out of the library is 404 before reaching this policy.
class LibraryItemPolicy < OrganizationScopedPolicy
  Context = Data.define(:organization, :item, :status) do
    def self.policy_class
      LibraryItemPolicy
    end

    def initialize(organization:, item: nil, status: nil)
      super
    end
  end

  def index?
    member?
  end

  def show?
    member? && visible?
  end

  alias favorite? show?

  def create?
    # The creator is the user, so any publish reach (:all or :own) covers it.
    can?(:edit_library) && (keeps_draft? || can?(:publish_library))
  end

  def update?
    return false if item.global?

    editable? && (status_unchanged? || publishable?)
  end

  def destroy?
    !item.global? && publishable?
  end

  def duplicate?
    can?(:edit_library) && visible?
  end

  private

  def item
    record.item
  end

  def requested_status
    record.status
  end

  def visible?
    item.global? ? item.published? : item.organization_id == organization.id
  end

  # assistant (:draft) only touches items that are drafts.
  def editable?
    case Organizations::PermissionMatrix.scope_for(member_role, :edit_library)
    when :all then true
    when :draft then item.status == "draft"
    else false
    end
  end

  def publishable?
    case Organizations::PermissionMatrix.scope_for(member_role, :publish_library)
    when :all then true
    when :own then item.created_by_id.present? && item.created_by_id == user.id
    else false
    end
  end

  # A new item defaults to draft; asking for draft is not publishing.
  def keeps_draft?
    requested_status.nil? || requested_status.to_s == "draft"
  end

  def status_unchanged?
    requested_status.nil? || requested_status.to_s == item.status
  end
end
