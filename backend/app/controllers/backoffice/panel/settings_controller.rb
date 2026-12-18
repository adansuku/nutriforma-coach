# frozen_string_literal: true

module Backoffice
  module Panel
    # Organization settings and members: GET /admin/panel/settings. Every
    # member sees the team; only the owner gets the forms (name, role, remove,
    # invitations) — see SettingsScreen.
    # PATCH /admin/panel/settings (organization[name]) renames the organization
    # (NUTRI-103); anybody but the owner gets 403.
    class SettingsController < BaseController
      include SettingsScreen

      def show
        authorize current_organization, :index?, policy_class: MembershipPolicy
        render_settings_screen
      end

      def update
        authorize current_organization
        @renamed_organization = RenameOrganization.new(current_organization, name_param).call
        return render_settings_screen(status: :unprocessable_content) if @renamed_organization.errors.any?

        audit_rename
        redirect_to_settings(t("backoffice.panel.settings.flash.renamed", name: @renamed_organization.name))
      end

      private

      def name_param
        params.expect(organization: [ :name ])[:name]
      end

      # Saving the same name changes nothing: no support event.
      def audit_rename
        @renamed_organization.saved_changes? ? audit_resource(@renamed_organization) : skip_support_audit!
      end
    end
  end
end
