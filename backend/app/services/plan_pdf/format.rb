# frozen_string_literal: true

module PlanPdf
  # Numbers, quantities, durations and dates as the PDF writes them
  # (NUTRI-039), in the current locale.
  module Format
    MACROS = %i[protein carbs fat].freeze

    module_function

    def t(key, **)
      I18n.t("plan_pdf.#{key}", **)
    end

    def number(value, precision: 0)
      ActiveSupport::NumberHelper.number_to_rounded(value, precision: precision, delimiter: I18n.t("number.format.delimiter"),
                                                           separator: I18n.t("number.format.separator"),
                                                           strip_insignificant_zeros: true)
    end

    # «120 g», «2,5 g» under 10 g, «0,04 g» of a spice, «1,25 kg» from a kilo.
    def grams(value)
      return t("units.kg", value: number(value / 1000.0, precision: 2)) if value.round >= 1000

      t("units.g", value: number(value, precision: grams_precision(value)))
    end

    def grams_precision(value)
      return 0 if value >= 10

      value < 0.1 ? 2 : 1
    end

    def kcal(value) = t("units.kcal", value: number(value))

    def minutes(value) = t("units.minutes", value: number(value))

    # «90 s», «2 min», «2 min 30 s».
    def seconds(value)
      return t("units.seconds", value: value) if value <= 90

      whole, rest = value.divmod(60)
      [ minutes(whole), (t("units.seconds", value: rest) if rest.positive?) ].compact.join(" ")
    end

    # «P 30 · HC 60 · G 12 g»; a missing target is left out.
    def macros(values)
      parts = MACROS.filter_map do |key|
        grams = values.public_send(key)
        grams && t("macros.#{key}", value: number(grams))
      end
      t("units.g", value: parts.join(" · ")) if parts.any?
    end

    # «4 × 6-8», «6 series», «6-8 rep.»
    def volume(exercise)
      return (t("exercise.sets", count: exercise.sets) if exercise.sets) if exercise.reps.nil?

      exercise.sets ? t("exercise.sets_reps", sets: exercise.sets, reps: exercise.reps) : t("exercise.reps", reps: exercise.reps)
    end

    def day(date) = I18n.l(date, format: t("formats.day")).upcase_first

    def date(date) = I18n.l(date, format: t("formats.date"))

    # «14 – 20 de diciembre de 2026»
    def range(from, to)
      return date(from) if from == to

      kind = if from.year != to.year then "other"
      elsif from.month != to.month then "same_year"
      else "same_month"
      end
      "#{I18n.l(from, format: t("formats.range_start.#{kind}"))} – #{date(to)}"
    end
  end
end
