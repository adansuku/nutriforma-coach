# frozen_string_literal: true

module Backoffice
  module Panel
    # Point edit of a meal of a client's calendar (NUTRI-053), in the
    # calendar's dialog:
    #   GET    …/calendar/meals/:id/edit?q=   the form; `q` searches the
    #          organization's recipe library (the Turbo Frame
    #          `calendar_meal_recipes` of the form takes only the results)
    #   PATCH  …/calendar/meals/:id           Calendar::EditMeal → calendar
    #   DELETE …/calendar/meals/:id           Calendar::DeleteItem → calendar
    # (from the dialog, a refresh of the calendar page: back_to_calendar)
    # Fields: recipe_id (sent only when it changes), servings, type, time,
    # notes. A refused edit (allergen of the client, recipe out of the
    # library, servings, time format) re-renders the dialog with the message
    # (422); diet warnings go with the notice as an alert. Not undoable;
    # the block it came from is never touched.
    class CalendarMealsController < BaseController
      include ClientCalendarScope
      include CalendarOperationFlow
      include CalendarItemEditing

      ATTRIBUTES = %w[recipe_id servings type time notes allow_substitutions].freeze
      SEARCH_LIMIT = 8

      before_action :authorize_write!, :ensure_active_client!, :refuse_engine_plans!
      before_action :load_meal

      def edit
        render_form
      end

      def update
        result = Calendar::EditMeal.new(organization: current_organization, coach_client: coach_client, meal: @calendar_record,
                                        attributes: meal_attributes).call
        audit_resource(result.meal)
        flash[:alert] = result.warnings.pluck(:message).join(" ") if result.warnings.any?
        back_to_calendar(notice: t("backoffice.panel.calendar.flash.meal_saved", recipe: result.meal.recipe.name))
      rescue Calendar::Error => e
        render_refused(e.message)
      rescue ActiveRecord::RecordInvalid => e
        render_refused(e.record.errors.full_messages.to_sentence)
      end

      def destroy
        name = @calendar_record.recipe.name
        Calendar::DeleteItem.new(organization: current_organization, coach_client: coach_client, item: @calendar_record).call
        audit_resource(@calendar_record)
        back_to_calendar(notice: t("backoffice.panel.calendar.flash.meal_deleted", recipe: name))
      end

      private

      def load_meal
        @calendar_record = calendar_item("meal")
      end

      # Blank inputs clear the column; the recipe only when it changes
      # (the current one may have left the library since).
      def meal_attributes
        @meal_attributes ||= begin
          attributes = params.permit(*ATTRIBUTES).to_h.transform_values { |value| value.to_s.strip.presence }
          attributes.delete("recipe_id") if attributes["recipe_id"].nil? || attributes["recipe_id"] == @calendar_record.recipe_id
          attributes.delete("servings") if attributes.key?("servings") && attributes["servings"].nil?
          attributes
        end
      end

      def render_refused(message)
        @error = message
        @values = form_values.merge(meal_attributes.symbolize_keys)
        render_form(status: :unprocessable_content)
      end

      def form_values
        record = @calendar_record
        { recipe_id: record.recipe_id, servings: record.servings || 1.0, type: record.type, time: record.time,
          notes: record.notes, allow_substitutions: record.allow_substitutions }
      end

      # The current recipe, the one chosen before a refusal and, with `q`,
      # the library's matches.
      def render_form(status: :ok)
        @values ||= form_values
        @query = params[:q].to_s.strip
        library = ::Library::RecipesQuery.new(organization: current_organization, user: panel_actor)
        @results = @query.present? ? library.call(q: @query).where.not(id: @calendar_record.recipe_id).limit(SEARCH_LIMIT).to_a : []
        chosen = @values[:recipe_id].to_s
        @chosen_recipe = Recipe.library_for(current_organization).find_by(id: chosen) if chosen != @calendar_record.recipe_id
        render_dialog :edit, status: status
      end
    end
  end
end
