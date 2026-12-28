# frozen_string_literal: true

module PlanPdf
  # Top of the first page (NUTRI-039): the document's title, the client and a
  # row with the dates, the coach and the goal. No cover page: paper counts.
  class HeaderSection
    def initialize(canvas)
      @canvas = canvas
    end

    def draw(content)
      header = content.header
      @canvas.title("NUTRIFORMA", size: 11, color: Canvas::ACCENT)
      @canvas.title(Format.t("title.#{content.request.include}"), size: 25)
      @canvas.title(header.client, size: 16)
      @canvas.move_down(6)
      draw_facts(facts(header, content.request))
      @canvas.move_down(5)
      @canvas.paragraph(Format.t("header.legend"), size: 9.5, color: Canvas::MUTED) if content.request.nutrition?
      @canvas.move_down(12)
    end

    private

    # [[label, main value, second line]]
    def facts(header, request)
      [
        [ :dates, Format.range(request.from, request.to), Format.t("header.days", count: request.days) ],
        ([ :coach, header.coach, header.organization ] if header.coach),
        ([ :goal, header.goal || header.sport || header.event, goal_detail(header) ] if header.goal || header.sport || header.event)
      ].compact
    end

    def goal_detail(header)
      event = header.event && Format.t("header.event_on", event: header.event, date: Format.date(header.event_date))
      [ (header.sport if header.goal && header.sport != header.event), event ].compact.join(" · ").presence
    end

    def draw_facts(facts)
      cells = facts.map do |label, value, detail|
        [ @canvas.muted(Format.t("header.#{label}")), "<b>#{@canvas.escape(value)}</b>", (@canvas.escape(detail) if detail) ]
          .compact.join("\n")
      end
      @canvas.table([ cells ], widths: [ @canvas.width / facts.size.to_f ] * facts.size) do |table|
        table.cells.style(borders: %i[top bottom], border_color: Canvas::INK, padding: [ 5, 10, 7, 0 ])
      end.draw
    end
  end
end
