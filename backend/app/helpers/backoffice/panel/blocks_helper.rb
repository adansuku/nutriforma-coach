# frozen_string_literal: true

module Backoffice
  module Panel
    # Display rules of the block editors (NUTRI-051). An exercise row of a
    # session shows its prescription fields by the block's sport
    # (Sport.metrics_for):
    #   - base columns (any sport, stored in their own column): sets, reps,
    #     rest_seconds, rounds, duration and distance_m; each one is shown
    #     when the sport lists its metric, and all of them without a sport;
    #   - duration is edited in minutes (`duration_minutes`) or in seconds
    #     (`work_seconds`) and always stored in `duration_seconds`;
    #   - the other sport metrics go to `metrics[...]`, shown when the sport
    #     lists them;
    #   - intensity and notes always.
    # A field that already has a value is always shown, so nothing is hidden
    # (and silently kept) after a sport change; the server validates.
    module BlocksHelper
      # field => sport metrics that make it visible
      BASE_FIELDS = {
        "sets" => %w[sets], "reps" => %w[reps], "rest_seconds" => %w[rest_seconds], "rounds" => %w[rounds],
        "duration" => %w[duration_minutes work_seconds], "distance_m" => %w[distance_m]
      }.freeze
      METRIC_FIELDS = (Sport::METRICS - BASE_FIELDS.values.flatten).freeze
      TEXT_METRICS = BlockExercise::TEXT_METRICS
      DURATION_UNITS = %w[minutes seconds].freeze
      DAYS_IN_WEEK = BlockSlot::DAYS_IN_WEEK
      # Stroke icons of the editors (24x24 viewBox, static markup).
      ICONS = {
        up: '<path d="M12 19V5M5.5 11.5L12 5l6.5 6.5"/>',
        down: '<path d="M12 5v14M18.5 12.5L12 19l-6.5-6.5"/>',
        copy: '<rect x="9" y="9" width="11" height="11" rx="2.5"/><path d="M15 9V6.5A2.5 2.5 0 0 0 12.5 4h-6A2.5 2.5 0 0 0 4 6.5v6A2.5 2.5 0 0 0 6.5 15H9"/>',
        trash: '<path d="M4 7h16M10 11v6M14 11v6M6 7l1 12.5a1.5 1.5 0 0 0 1.5 1.5h7a1.5 1.5 0 0 0 1.5-1.5L18 7M9 7V4.5h6V7"/>',
        plus: '<path d="M12 5v14M5 12h14"/>',
        close: '<path d="M6 6l12 12M18 6L6 18"/>',
        edit: '<path d="M4 20h4L19 9a2.8 2.8 0 0 0-4-4L4 16v4z"/><path d="M13.5 6.5l4 4"/>',
        back: '<path d="M15 6l-6 6 6 6"/>',
        notes: '<path d="M5 6h14M5 12h14M5 18h9"/>',
        document: '<path d="M14 3.5H7A1.5 1.5 0 0 0 5.5 5v14A1.5 1.5 0 0 0 7 20.5h10a1.5 1.5 0 0 0 1.5-1.5V8z"/><path d="M14 3.5V8h4.5M9 13h6M9 16.5h4"/>',
        download: '<path d="M12 4v11M7 10.5l5 5 5-5M5 20h14"/>'
      }.freeze

      # Metrics of a sport for the editor, nil without one (every base column).
      def self.sport_metrics(sport)
        sport.present? ? Sport.metrics_for(sport) : nil
      end

      # "minutes" unless the sport times its work in seconds (boxing rounds).
      def self.duration_unit(metrics)
        return "minutes" if metrics.nil? || metrics.include?("duration_minutes")

        metrics.include?("work_seconds") ? "seconds" : "minutes"
      end

      # Stored seconds → the value shown in `unit` (90 s → 1.5 min).
      def self.duration_value(seconds, unit)
        return if seconds.nil?
        return seconds if unit == "seconds"

        minutes = seconds / 60.0
        minutes == minutes.round ? minutes.round : minutes.round(2)
      end

      # Shown value → stored seconds; anything that isn't a finite number
      # ("abc", "Infinity", "NaN", "1e400") is kept as typed so the model
      # rejects it (422) instead of failing to round (500).
      def self.duration_seconds(value, unit)
        return if value.blank?

        number = Float(value.to_s.tr(",", "."), exception: false)
        return value if number.nil? || !number.finite?

        unit == "seconds" ? number.round : (number * 60).round
      end

      def self.field_visible?(field, metrics, value)
        return true if value.present?
        return BASE_FIELDS.key?(field) if metrics.nil?

        BASE_FIELDS.fetch(field, [ field ]).intersect?(metrics)
      end

      # Weeks a slot child takes in a program (at least one): a week is 1,
      # a program its length rounded up to whole weeks.
      def self.weeks_of(length_days)
        [ (length_days.to_i / DAYS_IN_WEEK.to_f).ceil, 1 ].max
      end

      # The paths are the static markup of ICONS, never user input.
      def block_icon(name, classes: "w-4 h-4")
        tag.svg(ICONS.fetch(name).html_safe, viewBox: "0 0 24 24", fill: "none", stroke: "currentColor",
                                             "stroke-width": "2", "stroke-linecap": "round", "stroke-linejoin": "round",
                                             class: classes, "aria-hidden": "true")
      end

      def block_kind_label(kind)
        t("backoffice.panel.blocks.editor.kind.#{kind}")
      end

      def block_sport_label(sport)
        sport.present? ? Sport.name_for(sport) : t("backoffice.panel.blocks.list.no_sport")
      end

      def block_items_label(block, count)
        t("backoffice.panel.blocks.list.items.#{block.kind}", count: count)
      end

      def block_metric_label(field, unit: "minutes")
        return t("sports.metrics.#{unit == 'seconds' ? 'work_seconds' : 'duration_minutes'}") if field == "duration"

        t("sports.metrics.#{field}")
      end

      # «Semana 3» / «Semanas 5–8» of a program slot.
      def block_program_weeks_label(day_offset, length_days)
        from = (day_offset.to_i / DAYS_IN_WEEK) + 1
        to = from + BlocksHelper.weeks_of(length_days) - 1
        scope = "backoffice.panel.blocks.editor.program"
        from == to ? t("#{scope}.week_label", number: from) : t("#{scope}.weeks_label", from: from, to: to)
      end

      def block_day_names
        t("backoffice.panel.blocks.editor.week.day_names")
      end

      def block_day_short
        t("backoffice.panel.blocks.editor.week.day_short")
      end
    end
  end
end
