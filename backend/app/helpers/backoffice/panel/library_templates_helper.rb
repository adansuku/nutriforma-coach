# frozen_string_literal: true

module Backoffice
  module Panel
    # Display helpers of the templates of Nutriforma (NUTRI-114): the library
    # tab, its read-only previews and the «Aplicar bloque» select.
    module LibraryTemplatesHelper
      TEMPLATES_SCOPE = "backoffice.panel.library.templates"

      def template_kind_options
        Block::KINDS.map { |kind| [ block_kind_label(kind), kind ] }
      end

      def template_group_label(group)
        group == BlockTemplateGroups::NUTRITION ? t("#{TEMPLATES_SCOPE}.nutrition_group") : block_sport_label(group)
      end

      # «Pádel · Semana» / «Día de dieta» above a preview's title.
      def template_eyebrow(template)
        [ (block_sport_label(template.sport) unless template.nutrition?), block_kind_label(template.kind) ]
          .compact.join(t("backoffice.panel.common.separator"))
      end

      # The name, with its sport when the name does not say it:
      # «Rondas de saco · Boxeo», «Semana de base de trail».
      def template_option_label(template)
        return template.name if template.sport.blank?

        sport = Sport.name_for(template.sport)
        said = I18n.transliterate(template.name).downcase.include?(I18n.transliterate(sport).downcase)
        said ? template.name : [ template.name, sport ].join(t("backoffice.panel.common.separator"))
      end

      # The prescription of an exercise row as short texts, the volume first:
      # ["3 × 12", "RPE: 7", "Descanso: 1 min"].
      def template_prescription(preview, session, row)
        items = preview.prescription(session, row).map { |item| template_labelled(item[:label], item[:value]) }
        [ template_volume(row), *items, template_rest(row.rest_seconds) ].compact
      end

      private

      def template_labelled(label, value)
        t("#{TEMPLATES_SCOPE}.show.labelled", label: label, value: value)
      end

      # Sets without reps are already one of PrescriptionSerializer's items.
      def template_volume(row)
        return if row.reps.blank?
        return template_labelled(t("sports.metrics.reps"), row.reps) if row.sets.nil?

        t("#{TEMPLATES_SCOPE}.show.sets_reps", sets: row.sets, reps: row.reps)
      end

      # Whole minutes as minutes («2 min»), anything else in seconds («90 s»).
      def template_rest(seconds)
        return unless seconds.to_i.positive?

        minutes = (seconds % 60).zero?
        value = t("#{TEMPLATES_SCOPE}.show.#{minutes ? 'minutes' : 'seconds'}", count: minutes ? seconds / 60 : seconds)
        t("#{TEMPLATES_SCOPE}.show.rest", value: value)
      end
    end
  end
end
