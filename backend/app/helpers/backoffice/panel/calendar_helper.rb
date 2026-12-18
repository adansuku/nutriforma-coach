# frozen_string_literal: true

module Backoffice
  module Panel
    # Display helpers of a client's calendar in the coach panel (NUTRI-053).
    # Figures come from ClientCalendarGrid; these only label and format them.
    module CalendarHelper
      SCOPE = "backoffice.panel.calendar"

      # The «Calendario» entry of a client's file: an active link the user
      # may read.
      def panel_calendar_readable?(link)
        link.active? && link.client_id.present? && ClientCalendarPolicy.new(panel_actor, link).show?
      end

      def panel_calendar_path(**overrides)
        backoffice_panel_client_calendar_path(coach_client, calendar_path_params(**overrides))
      end

      # «15 – 21 de diciembre de 2026» for a week, «Diciembre de 2026» for a month.
      def panel_calendar_range_label(range)
        return l(range.date, format: t("#{SCOPE}.formats.month")).upcase_first if range.month?

        panel_calendar_dates_label(range.from, range.to)
      end

      # «15 – 21 de diciembre de 2026», the years and months once when they match.
      def panel_calendar_dates_label(from, to)
        return panel_calendar_full_date(from) if from == to

        kind = if from.month == to.month then "same_month"
        elsif from.year == to.year then "same_year"
        else "other"
        end
        t("#{SCOPE}.formats.range", from: l(from, format: t("#{SCOPE}.formats.week.#{kind}.from")),
                                    to: l(to, format: t("#{SCOPE}.formats.week.#{kind}.to")))
      end

      def panel_calendar_weekday(date)
        l(date, format: "%a").upcase_first
      end

      # «martes, 15 de diciembre de 2026»
      def panel_calendar_full_date(date)
        l(date, format: t("#{SCOPE}.formats.full_date"))
      end

      def panel_calendar_servings(value)
        servings = value || 1.0
        t("#{SCOPE}.meal.servings", count: servings,
                                    value: number_with_precision(servings, precision: 2, strip_insignificant_zeros: true))
      end

      # «+7,5 %» (a true minus sign for negative deviations).
      def panel_calendar_percent(entry)
        return if entry[:percent].nil?

        sign = { 1 => "+", -1 => "\u2212" }.fetch(entry[:percent] <=> 0, "")
        # The unit and its spacing come from the locale (number.percentage.format).
        "#{sign}#{number_to_percentage(entry[:percent].abs, precision: 1, strip_insignificant_zeros: true)}"
      end

      # Stable hooks of an item card for drag and drop and point edits.
      def panel_calendar_item_data(type, item, date)
        { item_type: type, item_id: item.record.id, item_date: date.iso8601, item_completed: item.completed.to_s }
      end

      # A session type: a sport's vocabulary, else the engine's (mixed, rest).
      def panel_calendar_session_type(type)
        t("sports.session_types.#{type}", default: [ :"#{SCOPE}.session_types.#{type}", type.to_s.humanize ])
      end

      # Operations (NUTRI-053 T2) ----------------------------------------

      # The Turbo Frame inside the calendar's <dialog>: links and forms that
      # target it open the dialog (calendar_dialog_controller.js).
      def panel_calendar_dialog_target
        { turbo_frame: Backoffice::Panel::CalendarOperationFlow::DIALOG_FRAME }
      end

      # Where «Aplicar bloque» starts by default: the Monday of the week shown,
      # or today when the week shown is the current one.
      def panel_calendar_default_start(date = calendar_date)
        monday = date.beginning_of_week
        today = Time.zone.today
        (monday..monday + 6).cover?(today) ? today : monday
      end

      # The calendar page's own params (view / date / filter) as hidden
      # fields, so a write goes back to the same page.
      def panel_calendar_context_fields
        panel_calendar_hidden_fields(calendar_path_params)
      end

      # Hidden fields of a params hash (arrays as `name[]`).
      def panel_calendar_hidden_fields(fields)
        safe_join(fields.flat_map do |name, value|
          if value.is_a?(Array)
            value.map { |item| hidden_field_tag("#{name}[]", item, id: nil) }
          else
            [ hidden_field_tag(name, value, id: nil) ]
          end
        end)
      end

      # ISO weekday (1 = Monday) → short localized name.
      def panel_calendar_weekday_options
        names = t("date.abbr_day_names")
        (1..7).map { |day| [ day, names[day % 7].upcase_first ] }
      end

      # «3 sesiones y 21 comidas · 2 planes nuevos · 4 comidas sustituidas ·
      # Se mantienen 2 elementos completados por el cliente».
      def panel_calendar_report_summary(counts, kept: [])
        counts = counts.to_h.symbolize_keys
        scope = "#{SCOPE}.summary"
        created = %i[sessions meals].filter_map { |key| t("#{scope}.#{key}", count: counts[key]) if counts[key].to_i.positive? }
        parts = [ created.to_sentence.presence ]
        parts << t("#{scope}.plans_created", count: counts[:plans_created]) if counts[:plans_created].to_i.positive?
        %i[sessions_removed meals_removed].each do |key|
          parts << t("#{scope}.#{key}", count: counts[key]) if counts[key].to_i.positive?
        end
        parts << t("#{scope}.kept", count: kept.size) if kept.present?
        parts.compact.presence&.join(t("backoffice.panel.common.separator")) || t("#{scope}.nothing")
      end

      # «2 sesiones borradas · 5 comidas restauradas · 1 elemento devuelto a su sitio».
      def panel_calendar_undo_summary(report)
        scope = "#{SCOPE}.undo_summary"
        deleted = report[:deleted].to_h.values_at(:sessions, :meals).sum(&:to_i)
        restored = report[:restored].to_h.values_at(:sessions, :meals).sum(&:to_i)
        parts = []
        parts << t("#{scope}.deleted", count: deleted) if deleted.positive?
        parts << t("#{scope}.restored", count: restored) if restored.positive?
        parts << t("#{scope}.moved_back", count: report[:moved_back]) if report[:moved_back].to_i.positive?
        parts << t("#{SCOPE}.summary.kept", count: report[:kept].size) if report[:kept].present?
        parts << t("#{scope}.not_restored", count: report[:not_restored].size) if report[:not_restored].present?
        parts.presence&.join(t("backoffice.panel.common.separator")) || t("#{SCOPE}.summary.nothing")
      end

      # A session already on a date (a conflict entry of a report).
      def panel_calendar_conflict_session(entry)
        entry[:name].presence || t("sports.session_types.#{entry[:type]}", default: entry[:type].to_s)
      end

      # «Bloque aplicado · Programa 4 semanas»
      def panel_calendar_operation_title(operation)
        kind = t("#{SCOPE}.history.kinds.#{operation.kind}", default: operation.kind.to_s)
        name = operation.block&.name
        name.present? ? t("#{SCOPE}.history.with_block", kind: kind, block: name) : kind
      end

      # What an operation wrote (the API's counts), «Movido» for a move.
      def panel_calendar_operation_counts(operation)
        counts = CalendarOperationSerializer.call(operation)[:counts]
        return t("#{SCOPE}.history.moved", count: counts[:moved]) if operation.kind == "move"
        return t("#{SCOPE}.history.changed", count: counts[:changed]) if operation.kind == "adjustment"

        panel_calendar_report_summary(counts)
      end

      def panel_calendar_operation_dates(operation)
        from, to = operation.starts_on, operation.ends_on
        return if from.nil?
        return panel_calendar_full_date(from) if to.nil? || to == from

        t("#{SCOPE}.formats.range", from: l(from, format: t("#{SCOPE}.formats.short_date")),
                                    to: l(to, format: t("#{SCOPE}.formats.short_date")))
      end

      def panel_calendar_operation_author(operation)
        operation.performed_by&.name.presence || t("#{SCOPE}.history.support_author")
      end
    end
  end
end
