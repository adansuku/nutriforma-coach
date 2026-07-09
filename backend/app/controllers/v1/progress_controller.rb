# frozen_string_literal: true

module V1
  # Time series for the progress screen. GET /v1/progress
  class ProgressController < BaseController
    def show
      series = ProgressQuery.new(current_user).call(from: params[:from], to: params[:to])
      render json: series, status: :ok
    end
  end
end
