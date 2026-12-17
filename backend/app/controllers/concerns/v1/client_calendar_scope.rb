# frozen_string_literal: true

module V1
  # Shared lookup of a client's calendar (NUTRI-048). Scope first: an
  # organization the user doesn't belong to, or a client link out of their
  # reach (CoachClientPolicy::Scope: another coach's client, an unassigned
  # assistant), is 404; then ClientCalendarPolicy decides (→ 403): reads need
  # view_clients, writes assign_plans. `:client_id` is the coach link's id,
  # as in the clients routes. A Calendar::Error is 422
  # `{ error:, code:, details: }` (details only when there are any).
  module ClientCalendarScope
    extend ActiveSupport::Concern

    included do
      after_action :verify_authorized
      rescue_from Calendar::Error, with: :calendar_error
    end

    private

    def organization
      @organization ||= current_user.organizations.find(params[:organization_id])
    end

    def coach_client
      @coach_client ||= policy_scope(organization.coach_clients).includes(:client).find(params[:client_id])
    end

    def authorize_read!
      authorize coach_client, :show?, policy_class: ClientCalendarPolicy
    end

    def authorize_write!
      authorize coach_client, :edit?, policy_class: ClientCalendarPolicy
    end

    # Only an active link has a calendar (reads too: an unlinked client's
    # plans are theirs again).
    def ensure_active_client!
      raise Calendar::Error, :client_not_active unless coach_client.active? && coach_client.client_id.present?
    end

    def flag(key)
      ActiveModel::Type::Boolean.new.cast(params[key]) || false
    end

    # 201 { operation, report } or, for a dry run, 200 { dry_run: true, report }.
    def render_result(result, status: :created)
      if result.operation.nil?
        render json: { dry_run: true, report: result.report }, status: :ok
      else
        render json: { operation: CalendarOperationSerializer.call(result.operation), report: result.report },
               status: status
      end
    end

    def calendar_error(error)
      render json: { error: error.message, code: error.code, details: error.details.presence }.compact,
             status: :unprocessable_content
    end
  end
end
