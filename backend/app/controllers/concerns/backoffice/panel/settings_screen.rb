# frozen_string_literal: true

module Backoffice
  module Panel
    # The «Ajustes» screen of the coach panel (NUTRI-073): loads and renders
    # it for the settings page and for the member/invitation actions, which
    # re-render it with 422 and the error next to the row or form it belongs
    # to. Owner-only parts (role select, remove, invitations) are loaded only
    # when the role may manage members.
    module SettingsScreen
      extend ActiveSupport::Concern

      SETTINGS_FLASH_ID = "settings-flash"
      INVITATIONS_SECTION_ID = "member-invitations"

      included do
        helper_method :manage_members?, :manage_image_styles?, :rename_organization?
      end

      private

      def render_settings_screen(status: :ok)
        @memberships = current_organization.memberships.includes(:user).order(:created_at).to_a
        @row_errors ||= {}
        if manage_members?
          @invitations = pending_invitations
          @invitation ||= Invitation.new(role: Invitation::ROLES.first)
          @created_invitation = @invitations.find { |invitation| invitation.id == flash[:created_invitation_id] }
        end
        render "backoffice/panel/settings/show", status: status
      end

      def pending_invitations
        current_organization.invitations.pending.order(:created_at).to_a
      end

      # manage_members in Organizations::PermissionMatrix (owner only).
      def manage_members?
        return @manage_members if defined?(@manage_members)

        @manage_members = InvitationPolicy.new(panel_actor, current_organization).create?
      end

      # configure_organization (owner; staff in support mode): the link to
      # «Estilos de imagen» (NUTRI-057).
      def manage_image_styles?
        return @manage_image_styles if defined?(@manage_image_styles)

        @manage_image_styles = ImageStylePolicy.new(panel_actor, current_organization).index?
      end

      # configure_organization too: the form with the organization's name (NUTRI-103).
      def rename_organization?
        return @rename_organization if defined?(@rename_organization)

        @rename_organization = OrganizationPolicy.new(panel_actor, current_organization).update?
      end

      # Success: a Turbo Stream that patches the screen in place (plus the
      # flash), or a 303 back to the settings page without JavaScript.
      def respond_with_change(notice, streams)
        respond_to do |format|
          format.turbo_stream do
            flash.now[:notice] = notice
            render turbo_stream: [ *streams, settings_flash_stream ]
          end
          format.html { redirect_to backoffice_panel_settings_path, notice: notice, status: :see_other }
        end
      end

      def redirect_to_settings(notice)
        redirect_to backoffice_panel_settings_path, notice: notice, status: :see_other
      end

      def settings_flash_stream
        turbo_stream.update(SETTINGS_FLASH_ID, partial: "backoffice/shared/flash")
      end

      def invitations_section_stream
        turbo_stream.replace(INVITATIONS_SECTION_ID, partial: "backoffice/panel/settings/invitations",
                                                     locals: { invitations: pending_invitations })
      end

      def member_display_name(membership)
        membership.user.name.presence || membership.user.email
      end
    end
  end
end
