# frozen_string_literal: true

module Backoffice
  # Staff opens an organization's coach panel in support mode (NUTRI-075):
  #   POST /admin/organizations/:id/support
  # Stores the organization in the Admin's session, records `enter` (and
  # `exit` for the organization that was open before, if another one) and
  # lands on the panel. A coach never gets here: Backoffice::BaseController
  # sends them back to their own panel.
  class SupportSessionsController < BaseController
    include SupportSession

    def create
      organization = Organization.find(params[:id])
      if support_organization_id != organization.id
        end_support_session(current_admin)
        session[KEY] = organization.id
        record_support_event(:enter, admin: current_admin, organization_id: organization.id)
      end
      redirect_to backoffice_panel_root_path, status: :see_other
    end
  end
end
