# frozen_string_literal: true

module Backoffice
  module Panel
    # Display helpers of the PDF exports of a client's plan (NUTRI-039).
    module PlanExportsHelper
      PLAN_EXPORT_TONES = {
        "queued" => "ai-status-pending", "running" => "ai-status-pending", "succeeded" => "ai-status-done",
        "failed" => "ai-status-failed", "expired" => "ai-status-partial"
      }.freeze

      def plan_export_tone(export)
        PLAN_EXPORT_TONES.fetch(export.display_status)
      end

      # Whether the person looking is the one PlanExportJob will tell: nobody
      # in support mode, nor who turned that notice off.
      def plan_export_notice?(export)
        user = panel_author
        user.present? && export.requested_by_id == user.id &&
          NotificationPreference.enabled?(user, "plan_export_ready", "in_app")
      end

      # Back to the form with the same dates and content.
      def plan_export_retry_path(export)
        new_backoffice_panel_client_plan_export_path(
          coach_client, calendar_path_params(from: export.starts_on.iso8601, to: export.ends_on.iso8601, include: export.content)
        )
      end
    end
  end
end
