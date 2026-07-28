# frozen_string_literal: true

module V1
  # Substitute an exercise within a session.
  # POST /v1/session-exercises/:id/substitute
  class SessionExercisesController < BaseController
    after_action :verify_authorized

    def substitute
      record = owned_session_exercise
      authorize record
      substitution = ApplySubstitution.new(
        current_user, kind: "exercise", record: record,
        new_id: params.require(:exercise_id), reason: params[:reason]
      ).call

      render json: { session_exercise_id: record.id, exercise_id: record.reload.exercise_id,
                     substitution_id: substitution.id }, status: :ok
    end

    private

    # Ensure the session-exercise belongs to the current user's plan.
    def owned_session_exercise
      SessionExercise
        .joins(session: :training_plan)
        .where(training_plans: { user_id: current_user.id })
        .find(params[:id])
    end
  end
end
