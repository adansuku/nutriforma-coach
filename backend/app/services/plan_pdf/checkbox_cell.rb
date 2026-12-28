# frozen_string_literal: true

module PlanPdf
  # A table cell with an empty square to tick by hand (NUTRI-039).
  class CheckboxCell < Prawn::Table::Cell
    SIZE = 9

    # How far below the cell's top it starts, to sit on the text's first line.
    attr_writer :drop

    def natural_content_width = SIZE
    def natural_content_height = SIZE + drop

    def draw_content
      @pdf.line_width(0.8)
      @pdf.stroke_color(Canvas::INK)
      @pdf.stroke_rectangle([ 0.5, @pdf.cursor - drop ], SIZE, SIZE)
    end

    private

    def drop = @drop || 2.5
  end
end
