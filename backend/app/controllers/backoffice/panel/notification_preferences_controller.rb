# frozen_string_literal: true

module Backoffice
  module Panel
    # The coach's notification preferences, kind × channel (NUTRI-059):
    #   GET /admin/panel/notification_preferences
    #   PUT /admin/panel/notification_preferences   preferences[kind][channel]=0|1
    # Same data as the API (UpdateNotificationPreferences).
    class NotificationPreferencesController < BaseController
      before_action :leave_support_mode, if: :support_mode?

      def show
        authorize current_coach, :show?, policy_class: NotificationPreferencePolicy
        load_preferences
      end

      def update
        authorize current_coach, :update?, policy_class: NotificationPreferencePolicy
        UpdateNotificationPreferences.new(current_coach, entries).call
        redirect_to backoffice_panel_notification_preferences_path, status: :see_other,
                                                                    notice: t("backoffice.panel.notification_preferences.saved")
      end

      private

      def kinds
        NotificationCatalog.coach_kinds
      end

      def load_preferences
        @kinds = kinds
        @preferences = NotificationPreference.resolve(current_coach, kinds)
      end

      # Only the kinds and channels of the form; anything else is ignored.
      def entries
        submitted = params[:preferences]
        return [] unless submitted.respond_to?(:to_unsafe_h)

        values = submitted.to_unsafe_h
        kinds.product(NotificationCatalog::CHANNELS).filter_map do |kind, channel|
          value = values.dig(kind, channel)
          { kind: kind, channel: channel, enabled: value == "1" } if value.is_a?(String)
        end
      end

      def leave_support_mode
        skip_authorization
        redirect_to backoffice_panel_root_path
      end
    end
  end
end
