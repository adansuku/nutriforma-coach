# frozen_string_literal: true

module V1
  # The calendar operations of a client (NUTRI-048), latest first.
  #   GET  /v1/organizations/:organization_id/clients/:client_id/calendar/operations?limit=
  #   POST /v1/organizations/:organization_id/clients/:client_id/calendar/operations/:id/reapply
  class ClientCalendarOperationsController < BaseController
    include ClientCalendarScope

    DEFAULT_LIMIT = 20
    MAX_LIMIT = 100

    def index
      authorize_read!
      ensure_active_client!
      # `reapplies` preloaded: CalendarOperation#reapplicable? reads them.
      list = operations.includes(:reapplies).latest_first.limit(limit)
      render json: list.map { |operation| CalendarOperationSerializer.call(operation) }, status: :ok
    end

    def reapply
      authorize_write!
      operation = operations.find(params[:id])
      render_result(Calendar::ReapplyOperation.new(organization: organization, coach_client: coach_client,
                                                   operation: operation, performed_by: current_user).call)
    end

    private

    def operations
      CalendarOperation.where(organization: organization, client_id: coach_client.client_id)
    end

    def limit
      value = Integer(params[:limit].to_s, 10, exception: false)
      value ? value.clamp(1, MAX_LIMIT) : DEFAULT_LIMIT
    end
  end
end
