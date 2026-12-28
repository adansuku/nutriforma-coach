# frozen_string_literal: true

module V1
  # The authenticated user's plan as a PDF to print or share (NUTRI-039).
  # GET /v1/plans/pdf?from=&to=&include=all|training|nutrition
  # One week at most, by default the current one in the request's time zone.
  class PlanPdfsController < BaseController
    MAX_DAYS = 7

    after_action :verify_authorized
    rescue_from PlanPdf::Error, with: :unprintable

    def show
      authorize current_user, :show?, policy_class: PlanPdfPolicy
      range = PlanPdf::Request.parse!(from: params[:from], to: params[:to], include: params[:include],
                                      max_days: MAX_DAYS, today: Time.zone.today)
      pdf = PlanPdf::Renderer.call(PlanPdf::Document.call(client: current_user, request: range))
      send_data pdf, type: "application/pdf", disposition: "inline", filename: "plan-#{range.from.iso8601}.pdf"
    end

    private

    def unprintable(error)
      render json: { error: error.message }, status: :unprocessable_content
    end
  end
end
