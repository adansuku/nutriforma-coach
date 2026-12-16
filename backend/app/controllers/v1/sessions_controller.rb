# frozen_string_literal: true

module V1
  # Mark a whole training session as done by hand (does not touch its
  # exercises). PUT|DELETE /v1/sessions/:id/completion
  class SessionsController < BaseController
    after_action :verify_authorized

    def complete
      toggle(completed: true)
    end

    def uncomplete
      toggle(completed: false)
    end

    private

    def toggle(completed:)
      record = owned_session
      authorize record, :complete?
      ToggleCompletion.new(current_user, record: record, completed: completed).call
      completions = current_user.completions.where(entity_id: record.id).by_entity
      render json: CompletionSerializer.session(record, completions), status: :ok
    end

    # Ensure the session belongs to the current user's plan.
    def owned_session
      Session
        .joins(:training_plan)
        .where(training_plans: { user_id: current_user.id })
        .find(params[:id])
    end
  end
end
