# frozen_string_literal: true

module Backoffice
  module Panel
    # «Guardar día como bloque» on a client's calendar (NUTRI-053), in the
    # dialog:
    #   GET  …/calendar/days/:date/save_as_block/new   the name form
    #   POST …/calendar/days/:date/save_as_block       Blocks::SaveFromPlanDay → the block's editor
    # The day's meals come from the nutrition plan covering the date that
    # holds them (engine plans may overlap: the one with most meals that
    # day), as its `day` (date - starts_on + 1). The block is a draft of the
    # organization (LibraryItemPolicy create?, as «Nuevo bloque»). A day
    # without meals or a recipe no longer in the library re-renders the
    # dialog with the message (422).
    class CalendarDaysController < BaseController
      include ClientCalendarScope
      include CalendarOperationFlow
      include CalendarItemEditing
      include BlockEditorForm

      before_action :authorize_write!, :ensure_active_client!, :refuse_engine_plans!
      before_action :load_day

      def new
        @name = default_name
        render_form
      end

      def create
        authorize context(nil, status: "draft"), :create?
        @name = params[:name].to_s.strip
        return render_error(t("backoffice.panel.calendar.day_block.empty")) unless @plan

        block = Blocks::SaveFromPlanDay.call(organization: current_organization, user: panel_author, plan: @plan, day: @day,
                                             attributes: { name: @name, status: "draft" })
        audit_resource(block, action: :create)
        redirect_to edit_backoffice_panel_block_path(block), status: :see_other,
                                                            notice: t("backoffice.panel.calendar.flash.block_saved", name: block.name)
      rescue ActiveRecord::RecordInvalid => e
        render_error(e.record.errors.full_messages.to_sentence)
      end

      private

      def load_day
        @date = Date.iso8601(params[:date].to_s)
        @plan, @day = covering_plan_day
      rescue Date::Error
        raise ActiveRecord::RecordNotFound
      end

      # [plan, day] of the plan with most meals on the date, nil without any.
      def covering_plan_day
        meals = Calendar::DatedItems.meals_between(coach_client.client, @date, @date).to_a
        plan_id, = meals.group_by(&:nutrition_plan_id).max_by { |id, list| [ list.size, id ] }
        return unless plan_id

        plan = NutritionPlan.find(plan_id)
        [ plan, (@date - plan.starts_on).to_i + 1 ]
      end

      # «Ana · 21 dic»
      def default_name
        first = coach_client.client&.name.to_s.split.first.presence || helpers.panel_client_name(coach_client)
        t("backoffice.panel.calendar.day_block.default_name",
          client: first, date: l(@date, format: t("backoffice.panel.calendar.formats.short_date")))
      end

      def render_error(message)
        skip_support_audit!
        @error = message
        render_form(status: :unprocessable_content)
      end

      def render_form(status: :ok)
        @meals_count = @plan ? @plan.meals.where(day: @day).count : 0
        render_dialog :new, status: status
      end
    end
  end
end
