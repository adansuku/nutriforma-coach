# frozen_string_literal: true

module Backoffice
  module Panel
    # The operations of a client's calendar (NUTRI-053):
    #   GET  /admin/panel/clients/:client_id/calendar/operations               history (last HISTORY_LIMIT), in the dialog
    #   POST /admin/panel/clients/:client_id/calendar/undo                     Calendar::UndoOperation (the latest not undone)
    #   POST /admin/panel/clients/:client_id/calendar/operations/:id/reapply   Calendar::ReapplyOperation
    # Reading the history needs view_clients (an assigned assistant too);
    # undo and reapply assign_plans. An operation of another client is 404.
    class CalendarOperationsController < BaseController
      include ClientCalendarScope
      include CalendarOperationFlow

      HISTORY_LIMIT = 20

      before_action :authorize_read!, only: :index
      before_action :authorize_write!, except: :index
      before_action :ensure_active_client!

      def index
        # `reapplies` preloaded: CalendarOperation#reapplicable? reads them.
        @operations = operations.includes(:reapplies, :block, :performed_by).latest_first.limit(HISTORY_LIMIT).to_a
        render_dialog :index
      end

      def undo
        result = Calendar::UndoOperation.new(organization: current_organization, coach_client: coach_client,
                                             performed_by: panel_author).call
        audit_resource(result.operation)
        redirect_to backoffice_panel_client_calendar_path(coach_client, calendar_path_params), status: :see_other,
                                                                                             notice: undo_notice(result)
      end

      def reapply
        operation = operations.find(params[:id])
        result = Calendar::ReapplyOperation.new(organization: current_organization, coach_client: coach_client,
                                                operation: operation, performed_by: panel_author).call
        notice = t("backoffice.panel.calendar.flash.reapplied",
                   block: operation.block&.name.to_s,
                   summary: counts_summary(result.report[:counts], kept: result.report[:kept]))
        finish_operation(result, notice, date: operation.starts_on)
      end

      private

      def operations
        CalendarOperation.where(organization: current_organization, client_id: coach_client.client_id)
      end

      def undo_notice(result)
        t("backoffice.panel.calendar.flash.undone",
          kind: t("backoffice.panel.calendar.history.kinds.#{result.operation.kind}"),
          summary: helpers.panel_calendar_undo_summary(result.report))
      end
    end
  end
end
