# frozen_string_literal: true

module Backoffice
  module Panel
    # A client's calendar in the coach panel (NUTRI-053), read side: the
    # week (default) or month around `date`, filtered by kind.
    #   GET /admin/panel/clients/:client_id/calendar?view=week|month&date=YYYY-MM-DD&filter=all|training|nutrition
    # Data from ClientCalendarQuery (NUTRI-048); the grid, kcal and deviation
    # from ClientCalendarGrid. Who may write also gets the operations
    # (header actions, the saved blocks side panel, item moves).
    class ClientCalendarsController < BaseController
      include ClientCalendarScope

      before_action :authorize_read!, :ensure_active_client!

      def show
        @range = Calendar::ViewRange.new(view: calendar_view, date: calendar_date)
        query = ClientCalendarQuery.new(organization: current_organization, client: coach_client.client,
                                        from: @range.from, to: @range.to)
        @grid = ClientCalendarGrid.new(query, filter: calendar_filter)
        @profile = coach_client.client.profile
        load_operations if calendar_writable?
      end

      private

      # What «Deshacer» would revert (ClientCalendarQuery#undo_available?
      # is whether there is one) and the side panel's blocks.
      def load_operations
        @last_operation = CalendarOperation.where(organization: current_organization, client_id: coach_client.client_id)
                                           .not_undone.latest_first.includes(:block).first
        @undo_available = @last_operation.present?
        @side_blocks = calendar_side_blocks(kind: nil, q: nil)
      end
    end
  end
end
