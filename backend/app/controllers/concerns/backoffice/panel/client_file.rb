# frozen_string_literal: true

module Backoffice
  module Panel
    # The client's file of the coach panel (NUTRI-073/101), shared by
    # ClientsController (show, archive) and the «Equipo» actions
    # (ClientCoachesController, ClientAssistantsController).
    #
    #   coach_client            → the link, scope first: out of reach or of
    #                             another organization is 404
    #   client_file_id          → the param naming the link (:id; nested
    #                             controllers override it with :client_id)
    #   load_client_file        → what the file shows: overview and, for an
    #                             active client, the «Equipo» block
    #   redirect_to_client_file → 303 to the file with a notice
    #   render_client_file_error(error) → the file again, 422, with the
    #                             ManageCoachClient rule as @action_error
    module ClientFile
      extend ActiveSupport::Concern

      private

      def coach_client
        @coach_client ||= policy_scope(current_organization.coach_clients)
                          .includes(:coach, :client, :coach_client_assistants).find(client_file_id)
      end

      def client_file_id
        params[:id]
      end

      def load_client_file
        @link = coach_client
        @overview = ClientOverviewQuery.new(coach_client, today: Time.zone.today)
        load_team if coach_client.active?
      end

      def redirect_to_client_file(notice)
        redirect_to backoffice_panel_client_path(coach_client), status: :see_other, notice: notice
      end

      def render_client_file_error(error)
        @action_error = error.record.errors.full_messages.to_sentence
        @coach_client = nil
        load_client_file
        render "backoffice/panel/clients/show", status: :unprocessable_content
      end

      # «Equipo»: the assigned assistants, plus the options of the forms the
      # user may submit. The organization's members are loaded once.
      #   @team_assistants      → assigned assistants, by name
      #   @team_coaches         → owners and coaches (reassign? only)
      #   @available_assistants → assistants not yet assigned (manage_assistants? only)
      #   @org_has_assistants   → whether the organization has any assistant
      def load_team
        @team_assistants = coach_client.assistants.order(:name, :email).to_a
        link_policy = policy(coach_client)
        return unless link_policy.reassign? || link_policy.manage_assistants?

        members = current_organization.memberships.includes(:user).order(:created_at).to_a
        @team_coaches = members.select { |m| Organization::COACH_ROLES.include?(m.role) }.map(&:user) if link_policy.reassign?
        return unless link_policy.manage_assistants?

        assigned = @team_assistants.to_set(&:id)
        org_assistants = members.select { |m| m.role == "assistant" }.map(&:user)
        @org_has_assistants = org_assistants.any?
        @available_assistants = org_assistants.reject { |user| assigned.include?(user.id) }
      end
    end
  end
end
