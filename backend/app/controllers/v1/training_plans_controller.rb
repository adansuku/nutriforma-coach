# frozen_string_literal: true

module V1
  # Training plans of the authenticated user.
  # GET /v1/training-plans · GET /v1/training-plans/:id
  # POST /v1/training-plans/generate
  class TrainingPlansController < BaseController
    after_action :verify_authorized

    # Started plans first (the current one leads), upcoming after (NUTRI-048).
    def index
      authorize current_user, :index?, policy_class: TrainingPlanPolicy
      plans = current_user.training_plans.current_first(Time.zone.today)
      render json: plans.map { |p| TrainingPlanSerializer.list(p) }, status: :ok
    end

    def show
      plan = current_user.training_plans.find(params[:id])
      authorize plan
      render json: TrainingPlanSerializer.detail(plan), status: :ok
    end

    def generate
      authorize current_user, :generate?, policy_class: TrainingPlanPolicy
      return render_coach_managed_plans if current_user.coach_managed_plans?

      plan = GenerateTrainingPlan.new(current_user, week: params[:week]).call
      render json: TrainingPlanSerializer.detail(plan), status: :created
    rescue GenerateTrainingPlan::UnsupportedSport => e
      render json: { error: e.message }, status: :unprocessable_content
    rescue CoachPlanProtected => e
      render_coach_plan_protected(e)
    end
  end
end
