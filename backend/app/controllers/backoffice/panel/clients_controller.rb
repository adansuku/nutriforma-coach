# frozen_string_literal: true

module Backoffice
  module Panel
    # The organization's clients (NUTRI-073), over the same domain code as
    # the API (V1::OrganizationClientsController) and ClientOverviewQuery:
    #   GET  /admin/panel/clients              list (status filter + search)
    #   GET  /admin/panel/clients/new          invite form
    #   POST /admin/panel/clients              InviteClient → the new client's file
    #   GET  /admin/panel/clients/:id          the client's file (ClientOverviewQuery)
    #   POST /admin/panel/clients/:id/archive  revoke an invitation / archive a client
    # Scope first: a link out of reach or of another organization is 404.
    class ClientsController < BaseController
      def index
        authorize current_organization, :index?, policy_class: CoachClientPolicy
        @statuses = CoachClient.statuses_from_param(Array(params[:status]).join(","))
        @search = params[:q].to_s.strip
        links = policy_scope(current_organization.coach_clients)
        @clients = CoachClientsQuery.new(links).call(statuses: @statuses, search: @search).to_a
        # No link at all in reach (any status): the first-client empty state.
        @has_clients = @clients.any? || links.exists?
        @show_coach = current_role != "coach"
        # Filtering and searching only swap the list's Turbo Frame.
        render layout: "turbo_rails/frame" if turbo_frame_request?
      end

      def new
        authorize current_organization, :create?, policy_class: CoachClientPolicy
        load_support_coaches
      end

      # Coach = the current user: inviting on behalf of another coach is not
      # exposed to members yet. Staff in support mode (NUTRI-075) can't be
      # the coach: they pick one (`client[coach_id]`, default the oldest
      # owner) and the invitation has no inviter.
      def create
        authorize current_organization, :create?, policy_class: CoachClientPolicy
        # expect: a malformed form (client not a hash) is a 400, not a 500.
        attrs = params.expect(client: [ :email, :coach_id ])
        @email = attrs[:email].to_s
        link = invite_client(attrs)
        audit_resource(link)
        redirect_to backoffice_panel_client_path(link), status: :see_other,
                                                         notice: t("backoffice.panel.clients.invite.created")
      rescue ActiveRecord::RecordInvalid => e
        @errors = e.record.errors.full_messages
        load_support_coaches
        render :new, status: :unprocessable_content
      end

      def show
        authorize coach_client, :overview?
        load_overview
      end

      # As the API's archive: an invited link is revoked (its code stops
      # working), an active one ends the relationship.
      def archive
        authorize coach_client
        audit_resource(coach_client)
        was_invited = coach_client.invited?
        ManageCoachClient.new(coach_client).archive!
        notice = t("backoffice.panel.clients.show.#{was_invited ? 'revoked' : 'archived'}")
        redirect_to backoffice_panel_client_path(coach_client), status: :see_other, notice: notice
      rescue ActiveRecord::RecordInvalid => e
        @action_error = e.record.errors.full_messages.to_sentence
        coach_client.reload
        load_overview
        render :show, status: :unprocessable_content
      end

      private

      def invite_client(attrs)
        return InviteClient.new(organization: current_organization, invited_by: current_coach, email: @email).call unless support_mode?

        @coach_id = attrs[:coach_id].presence || default_support_coach_id
        InviteClient.new(organization: current_organization, invited_by: nil, inviter_role: current_role,
                         email: @email, coach_id: @coach_id).call
      end

      # The coaches staff may invite for (owners and coaches, oldest first).
      def load_support_coaches
        return unless support_mode?

        @support_coaches = current_organization.memberships.where(role: Organization::COACH_ROLES)
                                               .includes(:user).order(:created_at).map(&:user)
        @coach_id ||= default_support_coach_id
      end

      def default_support_coach_id
        current_organization.memberships.owners.order(:created_at).pick(:user_id)
      end

      def coach_client
        @coach_client ||= policy_scope(current_organization.coach_clients)
                          .includes(:coach, :client, :coach_client_assistants).find(params[:id])
      end

      def load_overview
        @link = coach_client
        @overview = ClientOverviewQuery.new(coach_client, today: Time.zone.today)
      end
    end
  end
end
