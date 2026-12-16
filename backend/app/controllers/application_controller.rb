# frozen_string_literal: true

class ApplicationController < ActionController::API
  include Pundit::Authorization

  # Consistent JSON error bodies per the API contract (docs/03-api).
  rescue_from ActiveRecord::RecordNotFound, with: :not_found
  rescue_from ActiveRecord::RecordInvalid, with: :unprocessable
  rescue_from Pundit::NotAuthorizedError, with: :forbidden

  private

  # Localized and generic: the raw exception message is English and names
  # the model, ids and SQL conditions of the lookup.
  def not_found(_error)
    render json: { error: I18n.t("errors.not_found") }, status: :not_found
  end

  def unprocessable(error)
    render json: { error: error.record.errors.full_messages.to_sentence }, status: :unprocessable_content
  end

  def forbidden(_error)
    render json: { error: I18n.t("errors.not_authorized") }, status: :forbidden
  end
end
