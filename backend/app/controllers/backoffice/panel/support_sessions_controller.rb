# frozen_string_literal: true

module Backoffice
  module Panel
    # Staff leaves support mode (NUTRI-075): DELETE /admin/panel/support
    # records `exit`, clears the session key and goes back to the
    # organization's staff page. Outside support mode it just goes home.
    class SupportSessionsController < BaseController
      skip_after_action :audit_support_write

      def destroy
        skip_authorization
        return redirect_to(backoffice_panel_root_path, status: :see_other) unless support_mode?

        organization = support_organization
        end_support_session(current_admin)
        redirect_to backoffice_organization_path(organization), status: :see_other,
                                                                notice: t("backoffice.support.exited", organization: organization.name)
      end
    end
  end
end
