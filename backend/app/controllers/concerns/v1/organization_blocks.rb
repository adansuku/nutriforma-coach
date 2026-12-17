# frozen_string_literal: true

module V1
  # Shared lookup of an organization's blocks (NUTRI-046). Scope first: an
  # organization the user doesn't belong to, or a block of another
  # organization, is 404; then the controller authorizes through
  # LibraryItemPolicy (→ 403), the same cells as the library.
  module OrganizationBlocks
    extend ActiveSupport::Concern

    included do
      after_action :verify_authorized
    end

    private

    def organization
      @organization ||= current_user.organizations.find(params[:organization_id])
    end

    def block
      @block ||= Block.where(organization_id: organization.id).find(params[:id])
    end

    def context(item = nil, status: nil)
      LibraryItemPolicy::Context.new(organization: organization, item: item, status: status)
    end
  end
end
