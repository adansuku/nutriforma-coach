# frozen_string_literal: true

module PlanPdf
  # A printed day of diet (NUTRI-039): a row per meal with its ingredients in
  # grams and its macros, and a last row with the day's totals and targets. A
  # meal left out for an allergen says only that.
  class NutritionSection
    WIDTHS = [ 20, 76, 306, 109 ].freeze

    def initialize(canvas)
      @canvas = canvas
    end

    def block(nutrition)
      table = @canvas.table([ header, *nutrition.meals.map { |meal| row(meal) }, total_row(nutrition) ].compact,
                            widths: WIDTHS, header: true) do |cells|
        cells.column(3).style(align: :right, padding_right: 4)
        cells.row(-1).style(borders: %i[top bottom], border_color: Canvas::INK) if nutrition.totals
      end
      Block.new(lead_height: @canvas.lead_height(table), drawing: -> { table.draw })
    end

    private

    def header
      [ "", *%w[meal recipe macros].map { |key| Format.t("meal.headers.#{key}") } ]
    end

    def row(meal)
      slot = [ "<b>#{Format.t("meal_types.#{meal.type || 'other'}")}</b>", meal.time ].compact.join("\n")
      return [ "", slot, excluded(meal), "" ] if meal.excluded

      [ @canvas.checkbox, slot, dish(meal), macros(meal.macros) ]
    end

    def excluded(meal)
      Format.t("meal.excluded_html", allergens: @canvas.escape(meal.excluded.to_sentence.downcase))
    end

    def dish(meal)
      servings = Format.t("meal.servings", count: meal.servings, value: Format.number(meal.servings, precision: 2))
      lines = [ "<b>#{@canvas.escape(meal.recipe)}</b> · #{servings}" ]
      lines << @canvas.escape(meal.ingredients.map { |item| ingredient(item) }.join(", ")) if meal.ingredients.any?
      lines << "<b>#{Format.t('meal.note')}</b> #{@canvas.escape(meal.notes)}" if meal.notes
      lines.join("\n")
    end

    def ingredient(item)
      text = item.grams ? "#{item.name} #{Format.grams(item.grams)}" : item.name
      item.note ? "#{text} (#{item.note})" : text
    end

    def macros(values)
      return Format.t("meal.no_kcal") unless values.complete

      "<b>#{Format.kcal(values.kcal)}</b>\n#{Format.macros(values)}"
    end

    def total_row(nutrition)
      totals = nutrition.totals
      return if totals.nil?

      [ "", "<b>#{Format.t('totals.label')}</b>", total_notes(nutrition).join("\n"),
        "<b>#{Format.kcal(totals.kcal)}</b>\n#{Format.macros(totals)}" ]
    end

    def total_notes(nutrition)
      target = nutrition.target
      [
        (Format.t("totals.target", values: [ Format.kcal(target.kcal), Format.macros(target) ].compact.join(" · ")) if target),
        (Format.t("totals.incomplete") unless nutrition.totals.complete),
        (Format.t("totals.excluded") if nutrition.meals.any?(&:excluded))
      ].compact
    end
  end
end
