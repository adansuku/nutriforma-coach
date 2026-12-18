# frozen_string_literal: true

module Backoffice
  module Panel
    # Plain words for the check-in inbox and review (NUTRI-061).
    module CheckinsHelper
      CHECKINS_SCOPE = "backoffice.panel.checkins"
      # Scales of the check-in form, as the athlete answers them.
      SCALES = %i[adherence energy hunger sleep performance].freeze

      # "Bajar las calorías un 10 %" / "Sin cambios en el volumen".
      # `percent` is a whole number of percent points.
      def panel_change_text(kind, percent)
        direction = percent.positive? ? "up" : (percent.negative? ? "down" : "same")
        t("#{CHECKINS_SCOPE}.changes.#{kind}.#{direction}", value: percent.abs)
      end

      # A volume fraction (-0.3) as percent points (-30).
      def panel_volume_percent(fraction)
        (fraction.to_f * 100).round
      end

      # One line for the inbox: what the engine proposes.
      def panel_proposal_summary(review)
        return t("#{CHECKINS_SCOPE}.proposal.none_short") unless review.proposal?

        changes = [ [ :kcal, review.delta_kcal.to_i ], [ :volume, panel_volume_percent(review.delta_volume) ] ]
                  .reject { |_kind, percent| percent.zero? }
        return t("#{CHECKINS_SCOPE}.proposal.no_figures_short") if changes.empty?

        changes.map { |kind, percent| panel_change_text(kind, percent) }.join(t("backoffice.panel.common.separator"))
      end

      # Who decided: the coach, or the staff (support mode leaves no user).
      def panel_decider(review)
        user = review.decided_by
        return t("#{CHECKINS_SCOPE}.decided.support") unless user

        user.name.presence || user.email
      end

      # The flash after deciding: what changed in the client's plans.
      def panel_decision_notice(result)
        key = "#{CHECKINS_SCOPE}.flash"
        case result.effect
        when :regeneration then t("#{key}.#{result.adjustment ? 'regeneration' : 'regeneration_unchanged'}")
        when :calendar_adjusted
          counts = result.counts.slice(:meals, :sessions, :nutrition_plans).reject { |_name, count| count.zero? }
          summary = counts.map { |name, count| t("#{key}.counts.#{name}", count: count) }.to_sentence
          t("#{key}.calendar_adjusted", summary: summary)
        # A rule with no figures (injury, digestion) changes nothing, whatever the plan.
        when :nothing_to_change then t("#{key}.#{changes_figures?(result.adjustment) ? 'nothing_to_change' : 'no_change'}")
        else t("#{key}.discarded")
        end
      end

      def changes_figures?(adjustment)
        adjustment.present? && (adjustment.delta_kcal.to_i != 0 || adjustment.delta_volume.to_f != 0)
      end

      # A check-in answer: "4 de 5", or the labels of the digestive questions.
      def panel_checkin_value(checkin, field)
        value = checkin.public_send(field)
        return if value.blank?

        case field
        when :weight then t("backoffice.panel.clients.show.kg", value: panel_kg(value))
        when :rpe then t("#{CHECKINS_SCOPE}.values.out_of", value: value, max: 10)
        when *SCALES then t("#{CHECKINS_SCOPE}.values.out_of", value: value, max: 5)
        when :digest_bloating, :digest_transit
          t("#{CHECKINS_SCOPE}.values.#{field}.v#{value}", default: value.to_s)
        else value.to_s
        end
      end
    end
  end
end
