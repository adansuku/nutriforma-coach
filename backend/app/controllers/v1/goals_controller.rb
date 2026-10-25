# frozen_string_literal: true

module V1
  # Date-bound goals of the authenticated user's profile.
  # GET/POST /v1/profiles/goals · PATCH/DELETE /v1/profiles/goals/:id
  class GoalsController < BaseController
    after_action :verify_authorized

    def index
      authorize profile, :show?, policy_class: ProfilePolicy
      render json: profile.goals.map { |g| GoalSerializer.call(g) }, status: :ok
    end

    def create
      authorize profile, :update?, policy_class: ProfilePolicy
      goal = profile.goals.create!(goal_params)
      render json: GoalSerializer.call(goal), status: :created
    end

    def update
      goal = profile.goals.find(params[:id])
      authorize goal
      goal.update!(goal_params)
      render json: GoalSerializer.call(goal), status: :ok
    end

    def destroy
      goal = profile.goals.find(params[:id])
      authorize goal
      goal.destroy!
      head :no_content
    end

    private

    def profile
      @profile ||= current_user.profile || (raise ActiveRecord::RecordNotFound)
    end

    def goal_params
      params.require(:goal).permit(
        :event_type, :target_date, :target_metric, :starting_level, :priority, :status
      )
    end
  end
end
