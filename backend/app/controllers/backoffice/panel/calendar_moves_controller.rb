# frozen_string_literal: true

module Backoffice
  module Panel
    # Moves a session or meal of a client's calendar (NUTRI-053): the item
    # card's «Mover a…» and ↑/↓ buttons, and a card dropped on another day.
    #   POST /admin/panel/clients/:client_id/calendar/move   type, id, to_date, position (optional)
    # Calendar::MoveItem (an undoable operation) → 303 to the same calendar
    # view; its errors (completed_item, same_date…) come back as alerts.
    class CalendarMovesController < BaseController
      include ClientCalendarScope
      include CalendarOperationFlow

      before_action :authorize_write!, :ensure_active_client!

      def create
        result = Calendar::MoveItem.new(organization: current_organization, coach_client: coach_client,
                                        performed_by: panel_author, type: params[:type], id: params[:id].to_s,
                                        to_date: params[:to_date], position: params[:position].presence).call
        moved = result.report[:moved]
        notice = if moved[:from_date] == moved[:to_date]
          t("backoffice.panel.calendar.flash.reordered")
        else
          t("backoffice.panel.calendar.flash.moved", date: helpers.panel_calendar_full_date(moved[:to_date]))
        end
        finish_operation(result, notice)
      end
    end
  end
end
