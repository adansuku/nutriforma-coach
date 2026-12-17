# frozen_string_literal: true

module V1
  # A client's calendar as the coach plans it (NUTRI-048). Contract in
  # docs/03-api → §13. Rules live in Calendar::* services.
  #   GET  /v1/organizations/:organization_id/clients/:client_id/calendar?from=&to=
  #   POST /v1/organizations/:organization_id/clients/:client_id/calendar/apply
  #   POST /v1/organizations/:organization_id/clients/:client_id/calendar/copy
  #   POST /v1/organizations/:organization_id/clients/:client_id/calendar/move
  #   POST /v1/organizations/:organization_id/clients/:client_id/calendar/engine-draft
  #   POST /v1/organizations/:organization_id/clients/:client_id/calendar/undo
  class ClientCalendarsController < BaseController
    include ClientCalendarScope

    MAX_RANGE_DAYS = 92

    def show
      authorize_read!
      ensure_active_client!
      from, to = range
      query = ClientCalendarQuery.new(organization: organization, client: coach_client.client, from: from, to: to)
      render json: { from: from.iso8601, to: to.iso8601, days: CalendarItemSerializer.days(query),
                     undo_available: query.undo_available? }, status: :ok
    end

    def apply
      authorize_write!
      raise Calendar::Error, :block_required if params[:block_id].blank?

      block = Block.where(organization_id: organization.id).find(params[:block_id])
      render_result(Calendar::ApplyBlock.new(**operation_args, block: block, starts_on: params[:starts_on],
                                                               until_on: params[:until], weekdays: params[:weekdays],
                                                               mode: params[:mode], dry_run: flag(:dry_run),
                                                               meal_type: params[:meal_type]).call)
    end

    def copy
      authorize_write!
      render_result(Calendar::CopyRange.new(**operation_args, from: params[:from], to: params[:to],
                                                              targets: params[:targets], scope: params[:scope],
                                                              mode: params[:mode], dry_run: flag(:dry_run)).call)
    end

    def move
      authorize_write!
      render_result(Calendar::MoveItem.new(**operation_args, type: params[:type], id: params[:id].to_s,
                                                             to_date: params[:to_date], position: params[:position]).call)
    end

    def engine_draft
      authorize_write!
      render_result(Calendar::EngineDraft.new(**operation_args, starts_on: params[:starts_on], scope: params[:scope],
                                                                mode: params[:mode], dry_run: flag(:dry_run)).call)
    end

    def undo
      authorize_write!
      render_result(Calendar::UndoOperation.new(**operation_args).call, status: :ok)
    end

    private

    def operation_args
      { organization: organization, coach_client: coach_client, performed_by: current_user }
    end

    # Default: the current ISO week in the request's zone.
    def range
      monday = Time.zone.today.beginning_of_week
      from = params[:from].present? ? Calendar::Params.date!(params[:from]) : monday
      to = params[:to].present? ? Calendar::Params.date!(params[:to]) : from + 6
      raise Calendar::Error, :until_before_start if to < from
      raise Calendar::Error.new(:span_too_long, max_days: MAX_RANGE_DAYS) if (to - from).to_i + 1 > MAX_RANGE_DAYS

      [ from, to ]
    end
  end
end
