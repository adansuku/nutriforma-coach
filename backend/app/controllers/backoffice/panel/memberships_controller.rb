# frozen_string_literal: true

module Backoffice
  module Panel
    # Owner actions on a member of the active organization, same rules as
    # V1::MembershipsController (ManageMembership keeps at least one owner):
    # PATCH  /admin/panel/memberships/:id  change role (membership[role])
    # DELETE /admin/panel/memberships/:id  remove from the organization
    # A membership of another organization is 404; a non-owner gets 403.
    class MembershipsController < BaseController
      include SettingsScreen

      def update
        authorize member
        audit_resource(member)
        ManageMembership.new(member).change_role!(params.expect(membership: [ :role ]).require(:role).to_s)
        notice = t("backoffice.panel.settings.flash.role_changed",
                   name: member_display_name(member), role: t("organizations.roles.#{member.role}"))
        # My own role drives the whole screen (and the nav): reload it.
        return redirect_to_settings(notice) if own_membership?

        respond_with_change(notice, [ member_row_stream ])
      rescue ActiveRecord::RecordInvalid => e
        member.reload
        render_member_error(e.record.errors.full_messages.to_sentence)
      end

      def destroy
        authorize member
        audit_resource(member)
        ManageMembership.new(member).remove!
        notice = t("backoffice.panel.settings.flash.removed", name: member_display_name(member))
        return redirect_to_settings(notice) if own_membership?

        respond_with_change(notice, [ turbo_stream.remove(member) ])
      rescue ActiveRecord::RecordInvalid => e
        render_member_error(e.record.errors.full_messages.to_sentence)
      end

      private

      # Scoped to the active organization: another organization's id is 404.
      def member
        @member ||= current_organization.memberships.includes(:user).find(params[:id])
      end

      def own_membership?
        member.user_id == panel_actor.id
      end

      def member_row_stream(error: nil)
        turbo_stream.replace(member, partial: "backoffice/panel/settings/member",
                                     locals: { membership: member, error: error })
      end

      # The service refused (e.g. the last owner): 422 with the reason on the
      # member's row.
      def render_member_error(message)
        respond_to do |format|
          format.turbo_stream { render turbo_stream: member_row_stream(error: message), status: :unprocessable_content }
          format.html do
            @row_errors = { member.id => message }
            render_settings_screen(status: :unprocessable_content)
          end
        end
      end
    end
  end
end
