# frozen_string_literal: true

module Backoffice
  module Panel
    # Display helpers of the coach panel's home and clients screens
    # (NUTRI-073). Every label comes from i18n: closed vocabularies stored as
    # keys are looked up, never shown raw (unknown values are shown as typed).
    module ClientsHelper
      include Backoffice::FormatHelper

      CLIENT_STATUSES = %w[active invited archived].freeze

      # The «Invitar cliente» actions (Pundit's `policy` would pick
      # OrganizationPolicy for an Organization record).
      def panel_can_invite_clients?
        CoachClientPolicy.new(panel_actor, current_organization).create?
      end

      # Whether the user manages the organization's members (owner): the
      # «Equipo» empty state then links to Ajustes to invite assistants.
      def panel_can_manage_members?
        InvitationPolicy.new(panel_actor, current_organization).create?
      end

      # Name the coach sees: the client's name, else their email, else the
      # invitation email, else a code-only invitation label.
      def panel_client_name(link)
        CoachClientSerializer.client_name(link).presence || t("backoffice.panel.common.code_only_invitation")
      end

      # "17 de diciembre de 2026", never 17/12.
      def panel_date(value)
        backoffice_date(value)
      end

      def panel_status_key(link)
        link.expired? ? "expired" : link.status
      end

      def panel_status_label(link)
        t("backoffice.panel.common.status.#{panel_status_key(link)}")
      end

      # One line under the client's name: since when, invited or archived.
      def panel_client_meta(link)
        case link.status
        when "active" then t("backoffice.panel.clients.list.since", date: panel_date(link.accepted_at || link.created_at))
        when "archived" then t("backoffice.panel.clients.list.archived_on",
                               date: panel_date(link.archived_at || link.created_at))
        else t("backoffice.panel.clients.list.invited_on", date: panel_date(link.created_at))
        end
      end

      def panel_alert_text(alert)
        case alert[:kind]
        when "injury"
          return t("backoffice.panel.dashboard.alerts.injury") if alert[:detail].blank?

          t("backoffice.panel.dashboard.alerts.injury_area", area: panel_value(:injury_area, alert[:detail]))
        when "invitation_expired"
          return t("backoffice.panel.dashboard.alerts.invitation_expired") if alert[:detail].blank?

          t("backoffice.panel.dashboard.alerts.invitation_expired_for", email: alert[:detail])
        else
          t("backoffice.panel.dashboard.alerts.#{alert[:kind]}", default: alert[:kind].to_s)
        end
      end

      # Labels of the profile's closed vocabularies that only the panel shows
      # (sex, diet, allergies, injury areas, goal events).
      def panel_value(kind, value)
        return if value.blank?

        t("backoffice.panel.common.values.#{kind}.#{value}", default: value.to_s)
      end

      def panel_sport(value)
        return if value.blank?

        t("sports.names.#{value}", default: value.to_s)
      end

      def panel_session_label(session)
        session.name.presence || t("sports.session_types.#{session.type}", default: session.type.to_s)
      end

      # "del 11 de enero de 2027 al 17 de enero de 2027": a plan covers
      # Rules::PlanCalendar::LENGTH days from starts_on (as the API's ends_on).
      def panel_plan_range(plan)
        return if plan.starts_on.nil?

        t("backoffice.panel.clients.show.plans.range", from: panel_date(plan.starts_on),
                                                       to: panel_date(plan.starts_on + (Rules::PlanCalendar::LENGTH - 1)))
      end

      def panel_plan_origin(plan)
        t("backoffice.panel.common.plan_origin.#{plan.origin}", default: plan.origin.to_s)
      end

      # Kilos with a comma in Spanish: 78,4.
      def panel_kg(value)
        backoffice_kg(value)
      end

      # Full web join link of an invitation (the athlete app's /join/<code>),
      # or nil while the app's web origin is not configured (APP_WEB_URL): a
      # bare path would not open from a chat message.
      def panel_web_join_url(link)
        origin = panel_app_web_origin
        return if origin.empty?

        "#{origin}/join/#{link.code}"
      end

      # How many links an invitation is shared with (the app link, plus the web
      # one when configured), to pluralize the copy around them.
      def panel_invite_link_count
        panel_app_web_origin.empty? ? 1 : 2
      end

      # The athlete app's web origin (APP_WEB_URL) without a trailing slash,
      # or "" when not configured. One reading for every invite helper.
      def panel_app_web_origin
        ENV.fetch("APP_WEB_URL", "").strip.chomp("/")
      end

      # Points of an inline SVG sparkline for a [{ date:, value: }] series,
      # in a width x height box with some padding; nil with < 2 points.
      def panel_sparkline_points(series, width:, height:, pad: 6)
        return if series.size < 2

        values = series.map { |point| point[:value].to_f }
        min, max = values.minmax
        range = (max - min).nonzero? || 1.0
        step = (width - (2 * pad)).to_f / (values.size - 1)
        values.each_with_index.map do |value, index|
          x = pad + (index * step)
          y = height - pad - ((value - min) / range * (height - (2 * pad)))
          "#{x.round(1)},#{y.round(1)}"
        end
      end
    end
  end
end
