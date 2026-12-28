# frozen_string_literal: true

module V1
  # History of adjustments applied by the rules engine. GET /v1/adjustments
  class AdjustmentsController < BaseController
    after_action :verify_authorized

    def index
      authorize current_user, :index?, policy_class: AdjustmentPolicy
      adjustments = Adjustment.joins(:checkin)
        .where(checkins: { user_id: current_user.id })
        .order(date: :desc)
      render json: adjustments.map { |a| AdjustmentSerializer.call(a) }, status: :ok
    end
  end
end
