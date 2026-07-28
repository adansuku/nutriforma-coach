# frozen_string_literal: true

module V1
  # Substitute the recipe of a meal.
  # POST /v1/meals/:id/substitute
  class MealsController < BaseController
    after_action :verify_authorized

    def substitute
      record = owned_meal
      authorize record
      substitution = ApplySubstitution.new(
        current_user, kind: "meal", record: record,
        new_id: params.require(:recipe_id), reason: params[:reason]
      ).call

      render json: { meal_id: record.id, recipe_id: record.reload.recipe_id,
                     substitution_id: substitution.id }, status: :ok
    end

    private

    # Ensure the meal belongs to the current user's plan.
    def owned_meal
      Meal
        .joins(:nutrition_plan)
        .where(nutrition_plans: { user_id: current_user.id })
        .find(params[:id])
    end
  end
end
