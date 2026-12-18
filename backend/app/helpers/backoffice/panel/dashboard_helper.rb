# frozen_string_literal: true

module Backoffice
  module Panel
    # Rows of the coach home's lists (NUTRI-073): { link:, name:, detail: },
    # where `link` is the CoachClient whose file the row opens. Items come
    # from CoachDashboardQuery (NUTRI-050).
    module DashboardHelper
      def panel_checkin_rows(checkins, active_links)
        checkins.map do |checkin|
          dashboard_row(active_links.fetch(checkin.user_id), [
            (t("backoffice.panel.dashboard.checkins.week", week: checkin.week) if checkin.week),
            panel_date(checkin.date),
            (t("backoffice.panel.dashboard.checkins.adherence", value: checkin.adherence) if checkin.adherence),
            (t("backoffice.panel.dashboard.checkins.energy", value: checkin.energy) if checkin.energy)
          ])
        end
      end

      # Pending reviews (NUTRI-061): each row opens its review.
      def panel_review_rows(reviews)
        reviews.map do |review|
          checkin = review.checkin
          dashboard_row(review.coach_client, [
            (t("backoffice.panel.dashboard.checkins.week", week: checkin.week) if checkin.week),
            panel_date(checkin.date),
            t("backoffice.panel.checkins.status.proposed")
          ]).merge(path: backoffice_panel_checkin_path(review))
        end
      end

      # Sessions carry `client_id` (the plan owner) and `on_date`.
      def panel_skipped_session_rows(sessions, active_links)
        sessions.map do |session|
          dashboard_row(active_links.fetch(session.read_attribute("client_id")),
                        [ panel_session_label(session), panel_date(session.read_attribute("on_date")) ])
        end
      end

      def panel_alert_rows(alerts)
        alerts.map { |alert| dashboard_row(alert[:link], [ panel_alert_text(alert), panel_date(alert[:date]) ]) }
      end

      private

      def dashboard_row(link, parts)
        { link: link, name: panel_client_name(link), detail: parts.compact.join(t("backoffice.panel.common.separator")) }
      end
    end
  end
end
