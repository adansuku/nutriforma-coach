# frozen_string_literal: true

module Backoffice
  module Panel
    # Display helpers of the coach panel's exercise library (NUTRI-051). Every
    # label comes from i18n; closed vocabularies stored as keys are looked up,
    # free-text values (a custom muscle group) are shown as typed.
    module LibraryHelper
      LIBRARY_SCOPE = "backoffice.panel.library"

      def library_type_label(type)
        return if type.blank?

        t("#{LIBRARY_SCOPE}.values.type.#{type}", default: type.to_s)
      end

      # One line under the exercise's name: sport · type · muscle group · level
      # (a repeated label, e.g. sport and type both "Fuerza", is shown once).
      def library_exercise_meta(exercise)
        [
          exercise.sport_name,
          library_type_label(exercise.type),
          value_label(:muscle_group, exercise.muscle_group),
          value_label(:level, exercise.level)
        ].compact.uniq.join(t("backoffice.panel.common.separator"))
      end

      def library_sport_options(current = nil)
        options = Sport.active.ordered.map { |sport| [ sport.name, sport.key ] }
        # A sport deactivated after the exercise was saved stays selectable,
        # so editing doesn't blank it.
        options << [ Sport.name_for(current), current ] if current.present? && options.none? { |_, key| key == current }
        options
      end

      def library_type_options
        Exercise::TYPES.map { |type| [ library_type_label(type), type ] }
      end

      def library_level_options
        Exercise::LEVELS.map { |level| [ value_label(:level, level), level ] }
      end

      def library_equipment_options
        %w[home gym].map { |equipment| [ value_label(:equipment, equipment), equipment ] }
      end

      # Free-text column: a value outside the known groups stays selectable.
      def library_muscle_group_options(current = nil)
        options = Exercise::MUSCLE_GROUPS.map { |group| [ value_label(:muscle_group, group), group ] }
        options << [ current, current ] if current.present? && Exercise::MUSCLE_GROUPS.exclude?(current)
        options
      end

      def library_status_options
        Catalogable::STATUSES.map { |status| [ t("backoffice.shared.status.#{status}"), status ] }
      end

      def library_origin_options
        ::Library::ItemsQuery::ORIGINS.map { |origin| [ t("#{LIBRARY_SCOPE}.origin.#{origin}"), origin ] }
      end

      # Metrics each sport allows (Sport.metrics_for), for the form's chips.
      def library_sport_metrics_map
        Sport.pluck(:key, :metrics).to_h
      end

      def library_can_create?
        library_policy(LibraryItemPolicy::Context.new(organization: current_organization)).create?
      end
    end
  end
end
