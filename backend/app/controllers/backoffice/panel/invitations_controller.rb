# frozen_string_literal: true

module Backoffice
  module Panel
    # Member invitations of the active organization, owner only, same rules
    # as V1::OrganizationInvitationsController:
    # POST   /admin/panel/invitations      invite (invitation[email], invitation[role])
    # DELETE /admin/panel/invitations/:id  revoke a pending invitation
    # An invitation of another organization is 404; a non-owner gets 403.
    class InvitationsController < BaseController
      include SettingsScreen

      def create
        authorize current_organization, :create?, policy_class: InvitationPolicy
        # Plain values, never mass-assigned: Invitation validates the role
        # against Invitation::ROLES (coach | assistant).
        # expect: a malformed form (invitation not a hash) is a 400, not a 500.
        attrs = params.expect(invitation: %i[email role])
        invitation = InviteMember.new(
          organization: current_organization, invited_by: panel_author,
          email: attrs[:email].to_s, role: attrs[:role].to_s
        ).call
        audit_resource(invitation)
        # Only the id travels in the flash; the token is read back from the DB.
        flash[:created_invitation_id] = invitation.id
        redirect_to_settings(t("backoffice.panel.settings.flash.invited", email: invitation.email))
      rescue ActiveRecord::RecordInvalid => e
        @invitation = e.record
        render_settings_screen(status: :unprocessable_content)
      end

      def destroy
        invitation = current_organization.invitations.find(params[:id])
        authorize invitation
        audit_resource(invitation)
        invitation.revoke!
        respond_with_change(t("backoffice.panel.settings.flash.revoked", email: invitation.email),
                            [ invitations_section_stream, turbo_stream.remove(created_invitation_id(invitation)) ])
      rescue ActiveRecord::RecordInvalid => e
        render_revoke_error(e.record.errors.full_messages.to_sentence)
      end

      private

      def created_invitation_id(invitation)
        "created_invitation_#{invitation.id}"
      end

      # Already expired, revoked or accepted: 422, the list is refreshed (it
      # is no longer pending) and the reason shown in the flash.
      def render_revoke_error(message)
        flash.now[:alert] = message
        respond_to do |format|
          format.turbo_stream do
            render turbo_stream: [ invitations_section_stream, settings_flash_stream ], status: :unprocessable_content
          end
          format.html { render_settings_screen(status: :unprocessable_content) }
        end
      end
    end
  end
end
