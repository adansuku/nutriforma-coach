# frozen_string_literal: true

module Backoffice
  module Panel
    # Shared lookup of a client's calendar in the coach panel (NUTRI-053),
    # as V1::ClientCalendarScope does for the API. Scope first: a link of
    # another organization or out of the user's reach is 404; then
    # ClientCalendarPolicy decides (→ the 403 page): reads need
    # view_clients, writes assign_plans. `:client_id` is the coach link's id.
    #
    #   coach_client           → the CoachClient link (client preloaded)
    #   authorize_read! / authorize_write!
    #   ensure_active_client!  → an invited or archived link has no calendar:
    #                            303 to the client's file with an alert
    #   calendar_writable?     → may write (edit?) and the engine does not
    #                            manage the client's plans (engine_plans)
    #   calendar_view / calendar_date / calendar_filter → the page's params,
    #                            lenient (unknown values fall back to the
    #                            defaults: week, today, all)
    #   calendar_path_params(**overrides) → view/date/filter for a calendar
    #                            URL, defaults left out (nil drops a key)
    #   calendar_side_blocks(kind:, q:) → the saved blocks of the side panel
    #                            (kinds of the filter, search), at most
    #                            SIDE_BLOCKS_LIMIT
    # A Calendar::Error goes back to the calendar with its message as alert
    # (a refused write: no support event).
    module ClientCalendarScope
      extend ActiveSupport::Concern

      SIDE_BLOCKS_LIMIT = 50
      # Block kinds the side panel offers for each calendar filter.
      SIDE_BLOCK_KINDS = { "all" => Block::KINDS, "training" => Block::TRAINING_KINDS,
                           "nutrition" => Block::NUTRITION_KINDS }.freeze

      included do
        rescue_from Calendar::Error, with: :calendar_error
        helper_method :coach_client, :calendar_writable?, :calendar_view, :calendar_date, :calendar_filter,
                      :calendar_path_params, :calendar_side_kinds
      end

      private

      def coach_client
        @coach_client ||= policy_scope(current_organization.coach_clients).includes(client: :profile)
                                                                          .find(params[:client_id])
      end

      def authorize_read!
        authorize coach_client, :show?, policy_class: ClientCalendarPolicy
      end

      def authorize_write!
        authorize coach_client, :edit?, policy_class: ClientCalendarPolicy
      end

      def ensure_active_client!
        return if coach_client.active? && coach_client.client_id.present?

        redirect_to backoffice_panel_client_path(coach_client), status: :see_other,
                                                                alert: t("backoffice.panel.calendar.inactive_client")
      end

      def calendar_writable?
        return @calendar_writable if defined?(@calendar_writable)

        @calendar_writable = ClientCalendarPolicy.new(panel_actor, coach_client).edit? && !coach_client.engine_plans
      end

      def calendar_view
        Calendar::ViewRange.view(params[:view])
      end

      def calendar_date
        @calendar_date ||= begin
          Date.iso8601(params[:date].to_s)
        rescue Date::Error
          Time.zone.today
        end
      end

      def calendar_filter
        ClientCalendarGrid.filter(params[:filter])
      end

      def calendar_path_params(**overrides)
        current = { view: calendar_view, date: (calendar_date.iso8601 if params[:date].present?),
                    filter: calendar_filter }
        current.merge(overrides).reject do |key, value|
          value.nil? || (key == :view && value == Calendar::ViewRange::DEFAULT_VIEW) ||
            (key == :filter && value == ClientCalendarGrid::FILTERS.first)
        end
      end

      # The kinds offered for the filter, and the selected one (nil = all).
      def calendar_side_kinds
        SIDE_BLOCK_KINDS.fetch(calendar_filter)
      end

      def calendar_side_blocks(kind:, q:)
        kinds = calendar_side_kinds.include?(kind.to_s) ? kind.to_s : calendar_side_kinds.join(",")
        BlocksQuery.new(organization: current_organization, user: panel_actor)
                   .call(kind: kinds, q: q.to_s.strip).limit(SIDE_BLOCKS_LIMIT).to_a
      end

      def calendar_error(error)
        skip_support_audit!
        redirect_to backoffice_panel_client_calendar_path(coach_client, calendar_path_params), status: :see_other,
                                                                                              alert: error.message
      end
    end
  end
end
