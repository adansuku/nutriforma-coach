# frozen_string_literal: true

module V1
  # Shared lookup of the blocks an organization can read: its own and the
  # published global templates (NUTRI-046, NUTRI-114). Scope first: an
  # organization the user doesn't belong to, a block of another organization
  # or a global draft is 404; then the controller authorizes through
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
      @block ||= Block.library_for(organization).find(params[:id])
    end

    def context(item = nil, status: nil)
      LibraryItemPolicy::Context.new(organization: organization, item: item, status: status)
    end

    # A global template is visible but read-only: say so instead of the
    # generic 403.
    def forbidden(error)
      record = error.record
      return super unless record.is_a?(LibraryItemPolicy::Context) && record.item&.global?

      render json: { error: I18n.t("errors.blocks.global_read_only") }, status: :forbidden
    end
  end
end
