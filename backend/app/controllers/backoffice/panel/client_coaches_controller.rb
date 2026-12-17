# frozen_string_literal: true

module Backoffice
  module Panel
    # «Equipo» of the client's file (NUTRI-101): change the client's coach.
    #   PATCH /admin/panel/clients/:client_id/coach  (client[coach_id])
    # Scope first (out of reach → 404), then CoachClientPolicy#reassign?
    # (reassign_clients: the owner, or staff in support mode → else 403).
    # ManageCoachClient checks the new coach is an owner/coach member and the
    # link isn't archived (→ the file again with the rule, 422).
    class ClientCoachesController < BaseController
      include ClientFile

      def update
        authorize coach_client, :reassign?
        audit_resource(coach_client)
        # expect: a malformed form (client not a hash) is a 400, not a 500.
        coach_id = params.expect(client: [ :coach_id ])[:coach_id].to_s
        ManageCoachClient.new(coach_client).update!(coach_id: coach_id)
        coach = coach_client.coach
        redirect_to_client_file(t("backoffice.panel.clients.team.coach_changed", name: coach.name.presence || coach.email))
      rescue ActiveRecord::RecordInvalid => e
        render_client_file_error(e)
      end

      private

      def client_file_id
        params[:client_id]
      end
    end
  end
end
