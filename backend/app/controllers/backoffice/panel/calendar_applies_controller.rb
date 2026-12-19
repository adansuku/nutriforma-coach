# frozen_string_literal: true

module Backoffice
  module Panel
    # «Aplicar bloque» on a client's calendar (NUTRI-053), in the dialog:
    #   GET  /admin/panel/clients/:client_id/calendar/apply/new?block_id=&starts_on=   the form
    #   POST /admin/panel/clients/:client_id/calendar/apply            dry run → preview
    #   POST /admin/panel/clients/:client_id/calendar/apply?confirm=1  Calendar::ApplyBlock → calendar
    # Fields in CalendarApplyForm. The block must be the organization's or a
    # published global template (NUTRI-114); any other is 404. Writes need assign_plans and an active link.
    class CalendarAppliesController < BaseController
      include ClientCalendarScope
      include CalendarOperationFlow

      before_action :authorize_write!, :ensure_active_client!

      def new
        @form = apply_form
        render_form
      end

      def create
        @form = apply_form
        raise Calendar::Error, :block_required if @form.block_id.blank?

        @block = Block.library_for(current_organization).find(@form.block_id)
        result = Calendar::ApplyBlock.new(organization: current_organization, coach_client: coach_client, block: @block,
                                          performed_by: panel_author, starts_on: @form.starts_on,
                                          until_on: @form.until_on, weekdays: @form.weekdays.presence,
                                          mode: @form.mode, meal_type: @form.meal_type, dry_run: !confirmed?).call
        return finish_applied(result) if confirmed?

        @report = result.report
        render_dialog :preview
      rescue Calendar::Error => e
        dialog_error(e) { render_form(status: :unprocessable_content) }
      end

      private

      def apply_form
        CalendarApplyForm.new(params, default_date: Time.zone.today)
      end

      # Every block of the organization and every published template of
      # Nutriforma (by sport, then name), by kind, for the block select.
      def render_form(status: :ok)
        query = BlocksQuery.new(organization: current_organization, user: panel_actor)
        @blocks = query.call.to_a.group_by(&:kind)
        @templates = BlockTemplateGroups.new(query.call(origin: "global").to_a).by_kind
        render_dialog :new, status: status
      end

      def finish_applied(result)
        notice = t("backoffice.panel.calendar.flash.applied",
                   block: @block.name, summary: counts_summary(result.report[:counts], kept: result.report[:kept]))
        finish_operation(result, notice, date: @form.starts_on)
      end
    end
  end
end
