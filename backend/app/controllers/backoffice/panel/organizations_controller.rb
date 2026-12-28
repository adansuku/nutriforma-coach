# frozen_string_literal: true

module Backoffice
  module Panel
    # Switch the active organization: PATCH /admin/panel/organization with
    # `organization_id`. Only organizations of the user's memberships (else 404).
    # In staff support mode (NUTRI-075) there is nothing to switch to: back
    # home, nothing changes (and nothing is audited).
    class OrganizationsController < BaseController
      skip_after_action :audit_support_write

      def update
        return leave_unchanged if support_mode?

        organization = current_coach.organizations.find(params.expect(:organization_id))
        authorize organization, :show?
        session[SESSION_ORGANIZATION_KEY] = organization.id
        redirect_to backoffice_panel_root_path, status: :see_other
      end

      private

      def leave_unchanged
        skip_authorization
        redirect_to backoffice_panel_root_path, status: :see_other
      end
    end
  end
end
