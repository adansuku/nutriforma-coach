# frozen_string_literal: true

module Backoffice
  module Panel
    # Switch the active organization: PATCH /admin/panel/organization with
    # `organization_id`. Only organizations of the user's memberships (else 404).
    class OrganizationsController < BaseController
      def update
        organization = current_coach.organizations.find(params.require(:organization_id))
        authorize organization, :show?
        session[SESSION_ORGANIZATION_KEY] = organization.id
        redirect_to backoffice_panel_root_path, status: :see_other
      end
    end
  end
end
