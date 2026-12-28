# frozen_string_literal: true

module PlanPdf
  # The annex with each week's shopping list (NUTRI-039), in two columns read
  # top to bottom, with a square per food.
  class ShoppingSection
    COLUMN = [ 20, 160, 66 ].freeze
    GAP = 19
    LEAD_HEIGHT = 100

    def initialize(canvas)
      @canvas = canvas
    end

    def draw(weeks)
      weeks = weeks.select(&:shopping)
      return if weeks.empty?

      @canvas.start_new_page
      @canvas.title(Format.t("shopping.title"), size: 19)
      @canvas.paragraph(Format.t("shopping.hint"), color: Canvas::MUTED)
      @canvas.move_down(10)
      weeks.each { |week| draw_week(week) }
    end

    private

    def draw_week(week)
      @canvas.keep(LEAD_HEIGHT)
      @canvas.title("#{Format.t('week', number: week.number)} · #{Format.range(week.from, week.to)}", size: 13, color: Canvas::ACCENT)
      @canvas.move_down(1)
      @canvas.rule(color: Canvas::INK, width: 0.8)
      draw_items(week.shopping.items) if week.shopping.items.any?
      draw_unlisted(week.shopping.unlisted) if week.shopping.unlisted.any?
      @canvas.move_down(16)
    end

    def draw_items(items)
      left, right = items.each_slice((items.size / 2.0).ceil).to_a
      rows = left.each_with_index.map { |item, index| [ *cells(item), "", *cells(right&.at(index)) ] }
      @canvas.table(rows, widths: [ *COLUMN, GAP, *COLUMN ]) do |table|
        table.columns([ 2, 6 ]).style(align: :right)
        table.column(3).style(borders: [])
        table.row(-1).columns(4..6).style(borders: []) if items.size.odd?
      end.draw
    end

    def cells(item)
      return [ "", "", "" ] if item.nil?

      [ @canvas.checkbox, @canvas.escape(item.name), (item.grams ? "<b>#{Format.grams(item.grams)}</b>" : Format.t("shopping.no_quantity")) ]
    end

    def draw_unlisted(recipes)
      @canvas.move_down(6)
      @canvas.paragraph(recipes.to_sentence, label: Format.t("shopping.unlisted"))
    end
  end
end
