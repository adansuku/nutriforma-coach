# frozen_string_literal: true

module V1
  # Nutrition plans of the authenticated user.
  # GET /v1/nutrition-plans · GET /v1/nutrition-plans/:id
  # POST /v1/nutrition-plans/generate
  class NutritionPlansController < BaseController
    after_action :verify_authorized

    def index
      authorize current_user, :index?, policy_class: NutritionPlanPolicy
      plans = current_user.nutrition_plans.order(week: :desc)
      render json: plans.map { |p| NutritionPlanSerializer.list(p) }, status: :ok
    end

    def show
      plan = current_user.nutrition_plans.find(params[:id])
      authorize plan
      render json: NutritionPlanSerializer.detail(plan), status: :ok
    end

    def generate
      authorize current_user, :generate?, policy_class: NutritionPlanPolicy
      plan = GenerateNutritionPlan.new(current_user, week: params[:week]).call
      render json: NutritionPlanSerializer.detail(plan), status: :created
    end
  end
end
