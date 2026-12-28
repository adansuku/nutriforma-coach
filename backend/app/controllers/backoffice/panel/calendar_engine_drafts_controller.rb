# frozen_string_literal: true

module Backoffice
  module Panel
    # «Borrador del motor» for the week shown on a client's calendar
    # (NUTRI-053): the rules engine proposes the week (Calendar::EngineDraft).
    #   POST /admin/panel/clients/:client_id/calendar/engine_draft            dry run → preview in the dialog
    #   POST /admin/panel/clients/:client_id/calendar/engine_draft?confirm=1  write → calendar
    # Params: starts_on (the week's Monday), scope (the filter), mode.
    class CalendarEngineDraftsController < BaseController
      include ClientCalendarScope
      include CalendarOperationFlow

      before_action :authorize_write!, :ensure_active_client!

      def create
        @fields = { starts_on: params[:starts_on].to_s.presence || calendar_date.beginning_of_week.iso8601,
                    scope: params[:scope].to_s.presence || calendar_filter,
                    mode: params[:mode].to_s.presence || CalendarOperation::MODES.first }
        result = Calendar::EngineDraft.new(organization: current_organization, coach_client: coach_client,
                                           performed_by: panel_author, dry_run: !confirmed?, **@fields).call
        return finish_drafted(result) if confirmed?

        @report = result.report
        render_dialog :preview
      rescue Calendar::Error => e
        dialog_error(e) { render_dialog :error, status: :unprocessable_content }
      end

      private

      def finish_drafted(result)
        notice = t("backoffice.panel.calendar.flash.engine_drafted",
                   summary: counts_summary(result.report[:counts], kept: result.report[:kept]))
        finish_operation(result, notice, date: @fields[:starts_on])
      end
    end
  end
end
