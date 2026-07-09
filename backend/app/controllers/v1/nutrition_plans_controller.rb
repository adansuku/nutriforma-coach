# frozen_string_literal: true

module V1
  # Nutrition plans of the authenticated user.
  # GET /v1/nutrition-plans · GET /v1/nutrition-plans/:id
  # POST /v1/nutrition-plans/generate
  class NutritionPlansController < BaseController
    def index
      plans = current_user.nutrition_plans.order(week: :desc)
      render json: plans.map { |p| NutritionPlanSerializer.list(p) }, status: :ok
    end

    def show
      plan = current_user.nutrition_plans.find(params[:id])
      render json: NutritionPlanSerializer.detail(plan), status: :ok
    end

    def generate
      plan = GenerateNutritionPlan.new(current_user, week: params[:week]).call
      render json: NutritionPlanSerializer.detail(plan), status: :created
    end
  end
end
