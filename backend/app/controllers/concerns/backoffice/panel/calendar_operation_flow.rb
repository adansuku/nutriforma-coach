# frozen_string_literal: true

module Backoffice
  module Panel
    # The two steps of a calendar operation in the coach panel (NUTRI-053):
    # the dialog's form posts without `confirm` → the service runs as a dry
    # run and the preview is rendered into the dialog's Turbo Frame
    # (`calendar_dialog`); the preview posts the same fields with
    # `confirm=1` (breaking out of the frame) → the real call → 303 to the
    # calendar with a summary and an «Deshacer» button.
    #
    #   confirmed?                 → the confirm step
    #   render_dialog(template)    → the dialog's content (a whole page
    #                                without Turbo); never a support event
    #   dialog_error(error) { … }  → a Calendar::Error: in the dialog, the
    #                                block re-renders it with @error (422);
    #                                on confirm, back to the calendar with
    #                                the alert
    #   finish_operation(result, notice) → audit + 303 to the calendar
    # Include after ClientCalendarScope.
    module CalendarOperationFlow
      extend ActiveSupport::Concern

      DIALOG_FRAME = "calendar_dialog"

      included do
        helper_method :confirmed?
      end

      private

      def confirmed?
        ActiveModel::Type::Boolean.new.cast(params[:confirm]) == true
      end

      def render_dialog(template, status: :ok)
        skip_support_audit!
        render template, status: status, layout: turbo_frame_request? ? "turbo_rails/frame" : "backoffice"
      end

      def dialog_error(error)
        return calendar_error(error) if confirmed?

        @error = error.message
        yield
      end

      # date: the week the calendar opens at (default: the one it showed).
      def finish_operation(result, notice, date: nil)
        audit_resource(result.operation)
        flash[:calendar_undo] = true
        overrides = date ? { date: date.to_date.iso8601 } : {}
        redirect_to backoffice_panel_client_calendar_path(coach_client, calendar_path_params(**overrides)),
                    status: :see_other, notice: notice
      end

      def counts_summary(counts, kept: [])
        helpers.panel_calendar_report_summary(counts, kept: kept)
      end
    end
  end
end
