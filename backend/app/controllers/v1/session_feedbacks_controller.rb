# frozen_string_literal: true

module V1
  # The athlete's feedback on a session (NUTRI-054).
  # PUT|DELETE /v1/sessions/:id/feedback
  class SessionFeedbacksController < BaseController
    after_action :verify_authorized

    def update
      record = owned_session
      authorize record, :feedback?
      SaveSessionFeedback.new(current_user, session: record, status: params[:status], rpe: params[:rpe],
                                            comment: params[:comment]).call
      render_state(record)
    end

    def destroy
      record = owned_session
      authorize record, :feedback?
      ClearSessionFeedback.new(current_user, session: record).call
      render_state(record)
    end

    private

    # Another user's session is 404.
    def owned_session
      Session
        .joins(:training_plan)
        .where(training_plans: { user_id: current_user.id })
        .find(params[:id])
    end

    def render_state(record)
      completions = current_user.completions.where(kind: "session", entity_id: record.id).by_entity
      feedbacks = SessionFeedback.by_session(current_user.id, record.id)
      render json: SessionFeedbackSerializer.call(record, completions, feedbacks), status: :ok
    end
  end
end
