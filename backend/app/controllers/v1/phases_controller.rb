# frozen_string_literal: true

module V1
  # Read-only phases of a goal belonging to the authenticated user's profile.
  # GET /v1/profiles/goals/:goal_id/phases · GET /v1/profiles/goals/:goal_id/phases/:id
  class PhasesController < BaseController
    after_action :verify_authorized

    def index
      authorize goal, :show?
      render json: goal.phases.map { |p| PhaseSerializer.call(p) }, status: :ok
    end

    def show
      phase = goal.phases.find(params[:id])
      authorize phase
      render json: PhaseSerializer.call(phase), status: :ok
    end

    private

    def profile
      @profile ||= current_user.profile || (raise ActiveRecord::RecordNotFound)
    end

    def goal
      @goal ||= profile.goals.find(params[:goal_id])
    end
  end
end
