# frozen_string_literal: true

module Backoffice
  module Panel
    # The saved blocks of a client's calendar side panel (NUTRI-053):
    #   GET /admin/panel/clients/:client_id/calendar/blocks?filter=&kind=&q=
    # The organization's blocks of the kinds the calendar's filter shows
    # (one kind with `kind`), searched by name; only the list's Turbo Frame
    # (`calendar_blocks`) is swapped. Only who may write sees the panel.
    class CalendarBlocksController < BaseController
      include ClientCalendarScope

      before_action :authorize_write!, :ensure_active_client!

      def index
        @side_kind = calendar_side_kinds.include?(params[:kind].to_s) ? params[:kind].to_s : nil
        @side_query = params[:q].to_s.strip
        @side_blocks = calendar_side_blocks(kind: @side_kind, q: @side_query)
        render layout: turbo_frame_request? ? "turbo_rails/frame" : "backoffice"
      end
    end
  end
end
