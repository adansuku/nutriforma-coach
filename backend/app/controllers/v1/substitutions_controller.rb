# frozen_string_literal: true

module V1
  # History of the user's substitutions. GET /v1/substitutions
  class SubstitutionsController < BaseController
    after_action :verify_authorized

    def index
      authorize current_user, :index?, policy_class: SubstitutionPolicy
      subs = current_user.substitutions.order(created_at: :desc)
      subs = subs.where(type: params[:type]) if params[:type].present?
      subs = subs.where(created_at: params[:from]..) if params[:from].present?
      render json: subs.map { |s| SubstitutionSerializer.call(s) }, status: :ok
    end
  end
end
