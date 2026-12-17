# frozen_string_literal: true

module Backoffice
  module Panel
    # «Copiar semana a…» and «Duplicar semana» on a client's calendar
    # (NUTRI-053), in the dialog:
    #   GET  /admin/panel/clients/:client_id/calendar/copy/new?date=   the form (the week of `date`)
    #   POST /admin/panel/clients/:client_id/calendar/copy             dry run → preview
    #   POST /admin/panel/clients/:client_id/calendar/copy?confirm=1   Calendar::CopyRange → calendar
    # «Duplicar semana» posts weeks=1 straight to the preview. Fields in
    # CalendarCopyForm; the scope defaults to the calendar's filter.
    class CalendarCopiesController < BaseController
      include ClientCalendarScope
      include CalendarOperationFlow

      before_action :authorize_write!, :ensure_active_client!

      def new
        @form = copy_form
        render_dialog :new
      end

      def create
        @form = copy_form
        result = Calendar::CopyRange.new(organization: current_organization, coach_client: coach_client,
                                         performed_by: panel_author, from: @form.from, to: @form.to,
                                         targets: @form.targets, scope: @form.scope, mode: @form.mode,
                                         dry_run: !confirmed?).call
        return finish_copied(result) if confirmed?

        @report = result.report
        render_dialog :preview
      rescue Calendar::Error => e
        dialog_error(e) { render_dialog :new, status: :unprocessable_content }
      end

      private

      def copy_form
        monday = calendar_date.beginning_of_week
        CalendarCopyForm.new(params, week: [ monday, monday + 6 ], scope: calendar_filter)
      end

      def finish_copied(result)
        notice = t("backoffice.panel.calendar.flash.copied",
                   summary: counts_summary(result.report[:counts], kept: result.report[:kept]))
        finish_operation(result, notice, date: @form.targets.first)
      end
    end
  end
end
