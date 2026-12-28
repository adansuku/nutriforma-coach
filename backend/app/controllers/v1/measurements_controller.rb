# frozen_string_literal: true

module V1
  # Body measurements and progress photos.
  # GET /v1/measurements · POST /v1/measurements
  class MeasurementsController < BaseController
    after_action :verify_authorized

    def index
      authorize current_user, :index?, policy_class: MeasurementPolicy
      measurements = current_user.measurements.order(date: :desc)
      render json: measurements.map { |m| MeasurementSerializer.call(m) }, status: :ok
    end

    def create
      measurement = current_user.measurements.build(measurement_params)
      authorize measurement
      measurement.save!
      render json: MeasurementSerializer.call(measurement), status: :created
    end

    private

    def measurement_params
      params.require(:measurement).permit(:date, :weight, :body_fat_pct, :photo_url, measurements: {})
    end
  end
end
