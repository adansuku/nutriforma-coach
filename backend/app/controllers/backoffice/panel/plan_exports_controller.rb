# frozen_string_literal: true

module Backoffice
  module Panel
    # «Exportar PDF» of a client's plan (NUTRI-039), in the calendar's dialog
    # (also on the client's file) or as whole pages without Turbo:
    #   GET  /admin/panel/clients/:client_id/plan_exports/new   the form (range and content; PlanExportForm)
    #   POST /admin/panel/clients/:client_id/plan_exports       PlanExports::Create → its card (422: the form)
    #   GET  /admin/panel/clients/:client_id/plan_exports/:id   its card, which polls itself while it is on its way
    #   GET  …/plan_exports/:id/download                        the file, in the browser or ?disposition=attachment
    # Reading the client's calendar is enough for all of it (the assistant
    # exports too), and an export is only found through its own client.
    class PlanExportsController < BaseController
      include ClientCalendarScope
      include CalendarOperationFlow

      before_action :authorize_read!, :ensure_active_client!
      before_action :set_export, only: %i[show download]

      def new
        @form = export_form
        render_dialog :new
      end

      def create
        @form = export_form
        from, to = @form.dates
        export = PlanExports::Create.call(link: coach_client, requested_by: panel_author, from: from, to: to,
                                          include: @form.include)
        audit_resource(export)
        redirect_to export_path(export), status: :see_other
      rescue PlanPdf::Error => e
        @error = e.message
        render_dialog :new, status: :unprocessable_content
      end

      def show
        render_dialog :show
      end

      # Sent from here after the policy check, never through a signed blob
      # URL, and kept out of every cache.
      def download
        return redirect_to export_path(@export), status: :see_other unless @export.downloadable?

        no_store
        send_data @export.file.download, type: "application/pdf", filename: @export.filename,
                                         disposition: params[:disposition] == "attachment" ? "attachment" : "inline"
      end

      private

      def set_export
        @export = coach_client.plan_exports.find(params[:id])
      end

      def export_form
        range = Calendar::ViewRange.new(view: calendar_view, date: calendar_date)
        PlanExportForm.new(params, shown: [ range.from, range.to ], include: calendar_filter)
      end

      def export_path(export)
        backoffice_panel_client_plan_export_path(coach_client, export, calendar_path_params)
      end
    end
  end
end
