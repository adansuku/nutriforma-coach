# frozen_string_literal: true

module V1
  # Point edits of a client's sessions (NUTRI-048): not operations, not
  # undoable, never touch the block. Calendar::EditSession / DeleteItem.
  #   PATCH  /v1/organizations/:organization_id/clients/:client_id/calendar/sessions/:id
  #   PUT    /v1/organizations/:organization_id/clients/:client_id/calendar/sessions/:id/exercises
  #   DELETE /v1/organizations/:organization_id/clients/:client_id/calendar/sessions/:id
  class ClientCalendarSessionsController < BaseController
    include ClientCalendarScope

    ATTRIBUTES = %i[name type duration_minutes notes sport allow_substitutions].freeze
    EXERCISE_FIELDS = [ :exercise_id, :sets, :reps, :rpe, :rest_seconds, :duration_seconds, :distance_m, :intensity,
                        :rounds, :notes, { metrics: {} } ].freeze

    def update
      authorize_write!
      edit(attributes: params.slice(*ATTRIBUTES).permit(*ATTRIBUTES).to_h, exercises: params.key?(:exercises) ? exercise_rows : nil)
    end

    def exercises
      authorize_write!
      edit(attributes: {}, exercises: exercise_rows)
    end

    def destroy
      authorize_write!
      Calendar::DeleteItem.new(organization: organization, coach_client: coach_client, item: session).call
      head :no_content
    end

    private

    def session
      ensure_active_client!
      @session ||= Calendar::MoveItem.find_item(coach_client.client, "session", params[:id])
    end

    def edit(attributes:, exercises:)
      edited = Calendar::EditSession.new(organization: organization, coach_client: coach_client, session: session,
                                         attributes: attributes, exercises: exercises).call
      render json: CalendarItemSerializer.edited_session(edited), status: :ok
    end

    # Plain hashes; anything malformed (null, a scalar, an entry that isn't
    # an object) stays as sent, so the service rejects it (422). A `metrics`
    # that isn't an object is kept so the model rejects it too.
    def exercise_rows
      value = params[:exercises]
      return value unless value.is_a?(Array)

      value.map do |row|
        next row unless row.is_a?(ActionController::Parameters)

        permitted = row.permit(*EXERCISE_FIELDS).to_h
        permitted[:metrics] = row[:metrics] if row.key?(:metrics) && !row[:metrics].is_a?(ActionController::Parameters)
        permitted
      end
    end
  end
end
