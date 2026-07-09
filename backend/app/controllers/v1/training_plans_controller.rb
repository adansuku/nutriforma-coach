# frozen_string_literal: true

module V1
  # Training plans of the authenticated user.
  # GET /v1/training-plans · GET /v1/training-plans/:id
  # POST /v1/training-plans/generate
  class TrainingPlansController < BaseController
    def index
      plans = current_user.training_plans.order(week: :desc)
      render json: plans.map { |p| TrainingPlanSerializer.list(p) }, status: :ok
    end

    def show
      plan = current_user.training_plans.find(params[:id])
      render json: TrainingPlanSerializer.detail(plan), status: :ok
    end

    def generate
      plan = GenerateTrainingPlan.new(current_user, week: params[:week]).call
      render json: TrainingPlanSerializer.detail(plan), status: :created
    end
  end
end
