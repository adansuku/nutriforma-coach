# frozen_string_literal: true

module PlanPdf
  # One week of the plan (NUTRI-039). Each day is a title followed by its
  # blocks (a session, the diet): a block knows how much of it must fit
  # (`lead_height`) so no title is left alone at the end of a page. A day with
  # nothing to do takes one line, and so does a week.
  class WeekSection
    DAY_TITLE_HEIGHT = 26

    def initialize(canvas)
      @canvas = canvas
      @training = TrainingSection.new(canvas)
      @nutrition = NutritionSection.new(canvas)
    end

    def draw(week, first:)
      empty = week.days.all? { |day| nothing?(day) }
      first || empty ? @canvas.keep(90) : @canvas.start_new_page
      @canvas.title("#{Format.t('week', number: week.number)} · #{Format.range(week.from, week.to)}", size: 15, color: Canvas::ACCENT)
      @canvas.move_down(2)
      @canvas.rule(color: Canvas::ACCENT, width: 1.5, gap: 10)
      return draw_empty_week if empty

      week.days.each { |day| draw_day(day) }
    end

    private

    def nothing?(day)
      day.training&.sessions.blank? && !day.training&.planned && day.nutrition&.meals.blank?
    end

    def draw_empty_week
      @canvas.paragraph(Format.t("empty.week"), color: Canvas::MUTED)
      @canvas.move_down(14)
    end

    def draw_day(day)
      blocks = blocks_of(day)
      return draw_short_day(day) if blocks.empty?

      notes = missing_parts(day)
      @canvas.keep(DAY_TITLE_HEIGHT + (notes.size * 16) + blocks.first.lead_height)
      @canvas.title(Format.day(day.date), size: 13)
      @canvas.move_down(1)
      @canvas.rule(color: Canvas::INK, width: 0.8, gap: 5)
      notes.each { |note| @canvas.paragraph(note, color: Canvas::MUTED) }
      @canvas.move_down(3) if notes.any?
      @canvas.continued_as(Format.t("day_continued", day: Format.day(day.date))) { draw_blocks(blocks) }
      @canvas.move_down(6)
    end

    def draw_blocks(blocks)
      blocks.each do |block|
        @canvas.keep(block.lead_height)
        block.draw
        @canvas.move_down(8)
      end
    end

    def blocks_of(day)
      day.training.then { |training| training ? training.sessions.map { |session| @training.block(session) } : [] } +
        (day.nutrition&.meals.present? ? [ @nutrition.block(day.nutrition) ] : [])
    end

    # «Descanso» on the line of the day's title.
    def draw_short_day(day)
      @canvas.keep(DAY_TITLE_HEIGHT)
      @canvas.pdf.formatted_text([ { text: Format.day(day.date), font: Fonts::TITLE, size: 13 },
                                   { text: "   #{missing_parts(day).join('  ')}", size: Canvas::BODY_SIZE, color: Canvas::MUTED } ])
      @canvas.rule(gap: 13)
    end

    # What this day lacks of what was asked for.
    def missing_parts(day)
      [
        (Format.t(day.training.planned ? "empty.rest" : "empty.training") if day.training && day.training.sessions.empty?),
        (Format.t("empty.nutrition") if day.nutrition && day.nutrition.meals.empty?)
      ].compact
    end
  end
end
