# frozen_string_literal: true

module V1
  # Nutrition plans of the authenticated user.
  # GET /v1/nutrition-plans · GET /v1/nutrition-plans/:id
  # POST /v1/nutrition-plans/generate
  class NutritionPlansController < BaseController
    after_action :verify_authorized

    # Started plans first (the current one leads), upcoming after (NUTRI-048).
    def index
      authorize current_user, :index?, policy_class: NutritionPlanPolicy
      plans = current_user.nutrition_plans.current_first(Time.zone.today)
      render json: plans.map { |p| NutritionPlanSerializer.list(p) }, status: :ok
    end

    def show
      plan = current_user.nutrition_plans.find(params[:id])
      authorize plan
      render json: NutritionPlanSerializer.detail(plan), status: :ok
    end

    def generate
      authorize current_user, :generate?, policy_class: NutritionPlanPolicy
      return render_coach_managed_plans if current_user.coach_managed_plans?

      generator = GenerateNutritionPlan.new(current_user, week: params[:week])
      plan = generator.call
      # unfilled_meals (NUTRI-022): slots the diet/allergy filter left
      # without an eligible recipe — surfaced instead of silently filling
      # them with something forbidden.
      body = NutritionPlanSerializer.detail(plan).merge(
        unfilled_meals: generator.unfilled_meals.map { |m| { day: m.day, type: m.type } }
      )
      render json: body, status: :created
    rescue CoachPlanProtected => e
      render_coach_plan_protected(e)
    end
  end
end
