# frozen_string_literal: true

module V1
  # The user's notification preferences by kind and channel (NUTRI-059).
  # GET /v1/notification_preferences · PUT /v1/notification_preferences
  class NotificationPreferencesController < BaseController
    after_action :verify_authorized

    def show
      authorize current_user, :show?, policy_class: NotificationPreferencePolicy
      render json: NotificationPreferencesSerializer.call(current_user), status: :ok
    end

    def update
      authorize current_user, :update?, policy_class: NotificationPreferencePolicy
      UpdateNotificationPreferences.new(current_user, entries).call
      render json: NotificationPreferencesSerializer.call(current_user), status: :ok
    end

    private

    # A malformed body (not a list of objects) is a 422 like any bad value.
    def entries
      list = params[:preferences]
      unless list.is_a?(Array) && list.all?(ActionController::Parameters)
        invalid = NotificationPreference.new
        invalid.errors.add(:base, :invalid)
        raise ActiveRecord::RecordInvalid, invalid
      end

      list.map { |item| item.permit(:kind, :channel, :enabled).to_h.symbolize_keys }
    end
  end
end
