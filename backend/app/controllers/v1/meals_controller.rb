# frozen_string_literal: true

module V1
  # Substitute the recipe of a meal or mark the meal as done.
  # POST /v1/meals/:id/substitute
  # PUT|DELETE /v1/meals/:id/completion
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

    def complete
      toggle(completed: true)
    end

    def uncomplete
      toggle(completed: false)
    end

    private

    def toggle(completed:)
      record = owned_meal
      authorize record, :complete?
      ToggleCompletion.new(current_user, record: record, completed: completed).call
      completions = Completion.for_plan(record.nutrition_plan).by_entity
      render json: CompletionSerializer.meal(record, completions), status: :ok
    end

    # Ensure the meal belongs to the current user's plan.
    def owned_meal
      Meal
        .joins(:nutrition_plan)
        .where(nutrition_plans: { user_id: current_user.id })
        .find(params[:id])
    end
  end
end
