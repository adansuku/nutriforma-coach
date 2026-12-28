# frozen_string_literal: true

module Backoffice
  module Panel
    # «Equipo» of the client's file (NUTRI-101): the client's assistants.
    #   POST   /admin/panel/clients/:client_id/assistants      (user_id)
    #   DELETE /admin/panel/clients/:client_id/assistants/:id  (:id = the assistant's user id)
    # Scope first (out of reach → 404), then CoachClientPolicy#manage_assistants?
    # (assign_plans: owner all, coach own → else 403). ManageCoachClient
    # checks the user is an assistant of the organization and the link isn't
    # archived (→ the file again with the rule, 422); both are idempotent.
    class ClientAssistantsController < BaseController
      include ClientFile

      def create
        authorize coach_client, :manage_assistants?
        audit_resource(coach_client, action: :update)
        ManageCoachClient.new(coach_client).add_assistant!(params[:user_id].to_s)
        assistant = coach_client.assistants.find_by(id: params[:user_id].to_s)
        redirect_to_client_file(team_notice(:assistant_added, assistant))
      rescue ActiveRecord::RecordInvalid => e
        render_client_file_error(e)
      end

      def destroy
        authorize coach_client, :manage_assistants?
        audit_resource(coach_client, action: :update)
        assistant = coach_client.assistants.find_by(id: params[:id])
        ManageCoachClient.new(coach_client).remove_assistant!(params[:id])
        redirect_to_client_file(team_notice(:assistant_removed, assistant))
      end

      private

      def client_file_id
        params[:client_id]
      end

      # Named after the assistant when there is one (a repeated removal has
      # nobody to name).
      def team_notice(key, assistant)
        return t("backoffice.panel.clients.team.#{key}_generic") if assistant.nil?

        t("backoffice.panel.clients.team.#{key}", name: assistant.name.presence || assistant.email)
      end
    end
  end
end
