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
    # The file's «Equipo» actions live in ClientCoachesController and
    # ClientAssistantsController (NUTRI-101), over the same ClientFile.
    class ClientsController < BaseController
      include ClientFile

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
        load_invite_coaches
      end

      # Coach = the current user unless `client[coach_id]` names another
      # owner/coach member: only who may reassign clients (the owner) can do
      # that (NUTRI-101, as the API; anyone else forcing it is a 403). Staff
      # in support mode (NUTRI-075) can't be the coach: they pick one
      # (default the oldest owner) and the invitation has no inviter.
      def create
        authorize current_organization, :create?, policy_class: CoachClientPolicy
        # expect: a malformed form (client not a hash) is a 400, not a 500.
        attrs = params.expect(client: [ :email, :coach_id ])
        @email = attrs[:email].to_s
        link = invite_client(attrs)
        audit_resource(link)
        redirect_to backoffice_panel_client_path(link), status: :see_other,
                                                         notice: t("backoffice.panel.clients.invite.created", count: helpers.panel_invite_link_count)
      rescue ActiveRecord::RecordInvalid => e
        @errors = e.record.errors.full_messages
        load_invite_coaches
        render :new, status: :unprocessable_content
      end

      def show
        authorize coach_client, :overview?
        load_client_file
      end

      # As the API's archive: an invited link is revoked (its code stops
      # working), an active one ends the relationship.
      def archive
        authorize coach_client
        audit_resource(coach_client)
        was_invited = coach_client.invited?
        ManageCoachClient.new(coach_client).archive!
        redirect_to_client_file(t("backoffice.panel.clients.show.#{was_invited ? 'revoked' : 'archived'}"))
      rescue ActiveRecord::RecordInvalid => e
        render_client_file_error(e)
      end

      private

      def invite_client(attrs)
        @coach_id = attrs[:coach_id].presence&.to_s
        return invite_as_support if support_mode?

        if @coach_id && @coach_id != current_coach.id
          authorize current_organization, :invite_for_another_coach?, policy_class: CoachClientPolicy
        end
        InviteClient.new(organization: current_organization, invited_by: current_coach, email: @email,
                         coach_id: @coach_id).call
      end

      def invite_as_support
        @coach_id ||= default_support_coach_id
        InviteClient.new(organization: current_organization, invited_by: nil, inviter_role: current_role,
                         email: @email, coach_id: @coach_id).call
      end

      # The coach select of the form (owners and coaches, oldest first):
      # always in support mode; for a member, when they may invite on behalf
      # of another coach and there is another one to pick. Default: the
      # current user (support mode: the oldest owner).
      def load_invite_coaches
        return unless support_mode? || CoachClientPolicy.new(panel_actor, current_organization).invite_for_another_coach?

        coaches = current_organization.memberships.where(role: Organization::COACH_ROLES)
                                      .includes(:user).order(:created_at).map(&:user)
        return if !support_mode? && coaches.size < 2

        @invite_coaches = coaches
        @coach_id ||= support_mode? ? default_support_coach_id : current_coach.id
      end

      def default_support_coach_id
        current_organization.memberships.owners.order(:created_at).pick(:user_id)
      end
    end
  end
end
