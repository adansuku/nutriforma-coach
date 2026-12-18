# frozen_string_literal: true

module V1
  # Point edits of a client's meals (NUTRI-048): not operations, not
  # undoable, never touch the block. Calendar::EditMeal / DeleteItem.
  #   PATCH  /v1/organizations/:organization_id/clients/:client_id/calendar/meals/:id  (→ meal + warnings)
  #   DELETE /v1/organizations/:organization_id/clients/:client_id/calendar/meals/:id
  class ClientCalendarMealsController < BaseController
    include ClientCalendarScope

    ATTRIBUTES = %i[recipe_id servings type time notes allow_substitutions].freeze

    def update
      authorize_write!
      result = Calendar::EditMeal.new(organization: organization, coach_client: coach_client, meal: meal,
                                      attributes: params.slice(*ATTRIBUTES).permit(*ATTRIBUTES).to_h).call
      render json: CalendarItemSerializer.edited_meal(result.meal).merge(warnings: result.warnings), status: :ok
    end

    def destroy
      authorize_write!
      Calendar::DeleteItem.new(organization: organization, coach_client: coach_client, item: meal).call
      head :no_content
    end

    private

    def meal
      ensure_active_client!
      @meal ||= Calendar::MoveItem.find_item(coach_client.client, "meal", params[:id])
    end
  end
end
