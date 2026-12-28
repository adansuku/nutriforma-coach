# frozen_string_literal: true

module PlanPdf
  # Draws a plan (PlanPdf::Content) as an A4 PDF to print in black and white
  # (NUTRI-039). Pure drawing: no Active Record. Every week starts a page, then
  # day by day the training and the diet with squares to tick by hand, and the
  # shopping lists at the end. → the file's bytes
  class Renderer
    FOOTER_SIZE = 8.5

    def self.call(content)
      new(content).call
    end

    def initialize(content)
      @content = content
      @canvas = Canvas.new(title: "#{Format.t("title.#{content.request.include}")} · #{Fonts.clean(content.header.client)}")
    end

    def call
      HeaderSection.new(@canvas).draw(@content)
      @content.weeks.each_with_index { |week, index| WeekSection.new(@canvas).draw(week, first: index.zero?) }
      ShoppingSection.new(@canvas).draw(@content.weeks)
      draw_footers
      @canvas.pdf.render
    end

    private

    def draw_footers
      pdf = @canvas.pdf
      origin = "#{Format.t('footer.generated', date: Format.date(@content.generated_on))} · #{Fonts.clean(@content.header.client)}"
      pdf.repeat(:all, dynamic: true) do
        pdf.fill_color(Canvas::MUTED)
        box = { at: [ 0, -14 ], width: @canvas.width, height: 12, size: FOOTER_SIZE, overflow: :truncate }
        pdf.text_box(origin, **box, width: @canvas.width - 100)
        pdf.text_box(Format.t("footer.page", page: pdf.page_number, total: pdf.page_count), **box, align: :right)
      end
    end
  end
end
