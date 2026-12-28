# frozen_string_literal: true

module Backoffice
  module Panel
    # Shared by the point edits of a client's calendar in the coach panel
    # (NUTRI-053): the session page, the meal dialog and «Guardar día como
    # bloque». Include after ClientCalendarScope.
    #
    #   refuse_engine_plans!   → before_action: while the engine manages the
    #                            client's plans nothing is edited (the
    #                            services refuse it too): back to the
    #                            calendar with the alert, before any form
    #   calendar_item(type)    → the client's session / meal (another
    #                            client's is 404)
    #   calendar_item_date     → the date the item sits on
    #   calendar_return_params → view/date/filter of the calendar to go back
    #                            to: the page's own, else the item's week
    #   back_to_calendar(notice:) → done: 303 to the calendar; from inside
    #                            the calendar's dialog (a Turbo Frame
    #                            request, whose redirect would land in the
    #                            frame) a Turbo Stream `refresh` of the page
    #                            instead, the flash kept for that reload
    module CalendarItemEditing
      extend ActiveSupport::Concern

      included do
        helper_method :calendar_item_date, :calendar_return_params
      end

      private

      def refuse_engine_plans!
        raise Calendar::Error, :engine_plans_enabled if coach_client.engine_plans
      end

      def calendar_item(type)
        @calendar_items ||= {}
        @calendar_items[type] ||= Calendar::MoveItem.find_item(coach_client.client, type, params[:id].to_s)
      end

      def calendar_item_date
        return @calendar_item_date if defined?(@calendar_item_date)

        record = @calendar_record
        @calendar_item_date = record && Calendar::DatedItems.dates_of(
          session_ids: record.is_a?(Session) ? [ record.id ] : [], meal_ids: record.is_a?(Meal) ? [ record.id ] : []
        ).first
      end

      def calendar_return_params
        date = params[:date].present? ? calendar_date : calendar_item_date
        calendar_path_params(date: date&.iso8601)
      end

      def calendar_return_path
        backoffice_panel_client_calendar_path(coach_client, calendar_return_params)
      end

      # A plain tag, without the request id turbo_stream.refresh adds (the
      # page that sent the form would ignore its own request's refresh).
      def back_to_calendar(notice:)
        return redirect_to(calendar_return_path, status: :see_other, notice: notice) unless turbo_frame_request?

        flash[:notice] = notice
        render turbo_stream: helpers.turbo_stream_action_tag(:refresh)
      end
    end
  end
end
