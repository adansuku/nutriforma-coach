# frozen_string_literal: true

module PlanPdf
  # The Prawn document of a plan and its few drawing primitives (NUTRI-039):
  # A4, home-printer margins, black text, grey hairlines and the brand's dark
  # green only as an accent: nothing is told by colour alone.
  #
  # Everything written here is data: `escape` (or plain text) is what keeps a
  # name with "<b>" or "&" from being read as Prawn's inline markup.
  class Canvas
    MARGINS = [ 40, 42, 50, 42 ].freeze # top, right, bottom, left
    INK = "111111"
    MUTED = "4A4A4A"
    LINE = "B5B5B5"
    SHADE = "F0F0F0"
    ACCENT = "087A3E"
    BODY_SIZE = 10
    # A cell can't be split between pages: an absurdly long text is cut well
    # before it fills one.
    CELL_LIMIT = 2500

    attr_reader :pdf

    delegate :bounds, :cursor, :move_down, :start_new_page, to: :pdf

    def initialize(title:)
      Prawn::Fonts::AFM.hide_m17n_warning = true
      @pdf = Prawn::Document.new(page_size: "A4", margin: MARGINS, compress: true,
                                 info: { Title: title, Author: "Nutriforma", Creator: "Nutriforma" })
      Fonts.register(@pdf)
      @pdf.fill_color(INK)
      @pdf.default_leading(1.5)
      @pdf.on_page_create { draw_continuation }
    end

    # While the block draws, every page it runs on to says so at the top: a
    # loose sheet must tell which day it belongs to.
    def continued_as(text)
      @continuation = Fonts.clean(text)
      yield
    ensure
      @continuation = nil
    end

    def width = bounds.width

    # User text for a table cell or a one-line label: one line, escaped.
    def escape(text)
      Fonts.clean(text).tr("\n", " ").truncate(CELL_LIMIT).gsub("&", "&amp;").gsub("<", "&lt;").gsub(">", "&gt;")
    end

    def muted(markup)
      "<color rgb='#{MUTED}'>#{markup}</color>"
    end

    def title(text, size:, color: INK)
      pdf.font(Fonts::TITLE) { pdf.text(Fonts.clean(text), size: size, color: color, leading: 0) }
    end

    # Flowing text (it may continue on the next page); never parsed as markup.
    def paragraph(text, size: BODY_SIZE, color: INK, label: nil)
      fragments = [ { text: Fonts.clean(text), size: size, color: color } ]
      fragments.unshift({ text: "#{label} ", size: size, color: color, styles: [ :bold ] }) if label
      pdf.formatted_text(fragments)
    end

    def rule(color: LINE, width: 0.5, gap: 4)
      pdf.line_width(width)
      pdf.stroke_color(color)
      pdf.stroke_horizontal_rule
      move_down(gap)
    end

    # A new page when less than `height` is left, so a title never ends a page.
    def keep(height)
      start_new_page if cursor < height && cursor < bounds.height
    end

    # Rows of inline markup (escaped by the caller) or cells, with hairlines.
    # Style the cells in the block: Prawn measures the rows right after it.
    def table(rows, widths:, header: false, &block)
      pdf.make_table(rows, header: header, column_widths: widths, width: widths.sum,
                           cell_style: { inline_format: true, size: 9.5, borders: [ :bottom ], border_width: 0.5,
                                         border_color: LINE, padding: [ 3.5, 6, 4.5, 0 ], leading: 1 }) do |table|
        table.row(0).style(background_color: SHADE, size: 9, font_style: :bold, padding: [ 2, 6, 3, 0 ]) if header
        block&.call(table)
      end
    end

    # What must fit for a table to start here: all of it, or just its header
    # and first row when it is too long to keep in one piece.
    def lead_height(table)
      table.height <= bounds.height / 2 ? table.height : table.row(0..1).height
    end

    def checkbox(**options)
      CheckboxCell.new(pdf, [ 0, cursor ], options)
    end

    private

    # In the top margin: Prawn puts the cursor back after this callback, so
    # nothing here can take room from the page's content.
    def draw_continuation
      return unless @continuation

      pdf.formatted_text_box([ { text: @continuation, font: Fonts::TITLE, size: 11, color: MUTED } ],
                             at: [ 0, bounds.top + 18 ], width: width, height: 14, overflow: :truncate)
    end
  end
end
