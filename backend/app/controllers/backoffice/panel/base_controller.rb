# frozen_string_literal: true

module Backoffice
  module Panel
    # Base of the coach panel (NUTRI-073): organization members signed in to
    # the backoffice through the Warden scope :coach. Shares the backoffice
    # layout with staff; the nav depends on `backoffice_area`.
    #
    # Pundit as in the API: scope first (a record of another organization or
    # out of reach is 404), then authorize (not allowed in the own
    # organization is a rendered 403 page).
    #
    # Staff support mode (NUTRI-075, SupportMode): an Admin who opened an
    # organization from the staff side uses the panel as its owner; Pundit
    # gets `panel_actor` (the coach or a SupportActor).
    class BaseController < WebController
      include Pundit::Authorization
      include SupportMode
      include Backoffice::NotFoundPage

      SESSION_ORGANIZATION_KEY = :panel_organization_id

      layout "backoffice"
      before_action :require_coach!
      after_action :verify_authorized
      rescue_from Pundit::NotAuthorizedError, with: :forbidden

      helper_method :current_coach, :current_organization, :current_membership, :coach_memberships,
                    :backoffice_area

      private

      def require_coach!
        return kick_out_former_member if current_coach && coach_memberships.empty?
        return if current_coach || support_mode?
        return leave_gone_support_organization if support_organization_gone?

        redirect_to(current_admin ? backoffice_dashboard_path : new_admin_session_path)
      end

      # The user lost every membership since signing in: the panel is no
      # longer theirs.
      def kick_out_former_member
        warden.logout(:coach)
        redirect_to new_admin_session_path, alert: I18n.t("backoffice.panel.access.no_memberships")
      end

      # Oldest first: the default active organization is the first one
      # joined. None in support mode (the switcher is hidden).
      def coach_memberships
        return [] unless current_coach

        @coach_memberships ||= current_coach.memberships.includes(:organization).order(:created_at).to_a
      end

      # The active organization's membership: the one stored in the session
      # while it is still one of theirs, otherwise the oldest. nil in
      # support mode.
      def current_membership
        @current_membership ||= begin
          selected = session[SESSION_ORGANIZATION_KEY]
          coach_memberships.find { |m| m.organization_id == selected } || coach_memberships.first
        end
      end

      def current_organization
        support_mode? ? support_organization : current_membership.organization
      end

      # The role the panel acts with: the membership's, or the owner's in
      # support mode.
      def current_role
        support_mode? ? SupportActor::ROLE : current_membership.role
      end

      def backoffice_area
        :coach
      end

      def warden
        request.env["warden"]
      end

      def pundit_user
        panel_actor
      end

      def forbidden
        render "backoffice/panel/shared/forbidden", status: :forbidden
      end
    end
  end
end
