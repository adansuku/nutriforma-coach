# frozen_string_literal: true

module Backoffice
  module Panel
    # Display rules of the nutrition block editors and list (NUTRI-052).
    # Every figure comes from the backend (Blocks::DraftNutrition /
    # Blocks::NutritionQuery); these helpers only format and label them. The
    # macro bar is the share of protein, carbs and fat in the kcal those
    # grams give (4/4/9 kcal per gram), computed here on the server.
    module NutritionBlocksHelper
      SCOPE = "backoffice.panel.blocks.nutrition"
      MACROS = %i[protein carbs fat].freeze
      KCAL_PER_GRAM = { protein: 4, carbs: 4, fat: 9 }.freeze
      LEVELS = %i[ok warn off].freeze

      # A row key (the stored row id or the client's key) as a safe DOM id part.
      def nutrition_dom_key(key)
        key.to_s.gsub(/[^A-Za-z0-9_-]/, "")
      end

      def nutrition_row_figure_id(key)
        "nutrition-row-#{nutrition_dom_key(key)}"
      end

      def nutrition_meal_figure_id(meal_type)
        "nutrition-meal-#{meal_type}"
      end

      def nutrition_day_figure_id(day_offset)
        "nutrition-day-#{day_offset}"
      end

      def nutrition_kcal(value)
        t("#{SCOPE}.kcal", value: number_with_delimiter(value.to_i))
      end

      def nutrition_grams(value)
        number_with_precision(value.to_f, precision: 1, strip_insignificant_zeros: true)
      end

      # "P 32 g · C 45 g · G 18 g"
      def nutrition_macros_line(totals)
        MACROS.map { |macro| t("#{SCOPE}.macro_short.#{macro}", value: nutrition_grams(totals[macro])) }
              .join(t("backoffice.panel.common.separator"))
      end

      # { protein: 30, carbs: 45, fat: 25 } (whole percentages of the macro
      # kcal), nil when the macros add no kcal.
      def nutrition_macro_split(totals)
        kcal = MACROS.to_h { |macro| [ macro, totals[macro].to_f * KCAL_PER_GRAM[macro] ] }
        sum = kcal.values.sum
        return unless sum.positive?

        kcal.transform_values { |value| (value * 100 / sum).round }
      end

      # Servings as an <input type=number> value: 1.0 → "1", 1.25 → "1.25";
      # anything typed that isn't a number is shown as typed.
      def nutrition_servings_value(value)
        number = Float(value.to_s.strip, exception: false)
        return value.to_s if number.nil?

        number == number.round ? number.round.to_s : number.round(2).to_s
      end

      def nutrition_meal_label(meal_type)
        t("backoffice.values.recipe_tag.#{meal_type}", default: meal_type.to_s)
      end

      # «2 150 kcal de 2 000 · +7,5 %» for a deviation entry of a key.
      def nutrition_deviation_text(key, entry)
        actual = key == :kcal ? number_with_delimiter(entry[:actual].to_i) : nutrition_grams(entry[:actual])
        goal = key == :kcal ? number_with_delimiter(entry[:target].to_i) : nutrition_grams(entry[:target])
        text = t("#{SCOPE}.deviation.values.#{key}", actual: actual, target: goal)
        return text if entry[:percent].nil?

        percent = number_with_precision(entry[:percent].abs, precision: 1, strip_insignificant_zeros: true)
        # A true minus sign (U+2212), not a hyphen, for negative deviations.
        sign = { 1 => "+", -1 => "\u2212" }.fetch(entry[:percent] <=> 0, "")
        "#{text}#{t('backoffice.panel.common.separator')}#{sign}#{percent} %"
      end

      def nutrition_level_label(level)
        t("#{SCOPE}.deviation.levels.#{level}")
      end

      # Summary line of a nutrition block in the list / pickers: kcal (a
      # week's daily average) and macros, «incompleto» when a recipe lacks kcal.
      def nutrition_summary_line(summary)
        return if summary.nil?

        week = !summary[:days_count].nil?
        totals = week ? summary[:daily_average] : summary[:totals]
        return t("#{SCOPE}.no_days") if totals.nil?

        kcal = week ? t("#{SCOPE}.kcal_per_day", value: number_with_delimiter(totals[:kcal].to_i)) : nutrition_kcal(totals[:kcal])
        [ kcal, nutrition_macros_line(totals) ].join(t("backoffice.panel.common.separator"))
      end

      def nutrition_target_value(block, key)
        target = block.target
        target.is_a?(Hash) ? target[key.to_s] : nil
      end
    end
  end
end
