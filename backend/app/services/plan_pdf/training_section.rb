# frozen_string_literal: true

module PlanPdf
  # A printed session (NUTRI-039): a square to tick, its name and data, the
  # coach's notes, and either the table of exercises with the metrics of its
  # sport or, for an engine run, the steps of its guide.
  class TrainingSection
    EXERCISE_WIDTHS = [ 20, 194, 76, 151, 70 ].freeze
    GUIDE_WIDTHS = [ 20, 120, 60, 311 ].freeze

    def initialize(canvas)
      @canvas = canvas
    end

    def block(session)
      heading = heading(session)
      body = body(session)
      Block.new(lead_height: heading.height + note_height(session) + (body ? @canvas.lead_height(body) : 0), drawing: lambda {
        heading.draw
        draw_notes(session)
        body&.draw
      })
    end

    private

    def heading(session)
      title = session.name || session.type || Format.t("session.untitled")
      facts = [ (session.type if session.name), (session.sport unless session.sport == session.type),
                (Format.minutes(session.duration_minutes) if session.duration_minutes) ].compact
      text = "<font size='11.5'><b>#{@canvas.escape(title)}</b></font>"
      text += "   #{@canvas.muted(@canvas.escape(facts.join(' · ')))}" if facts.any?
      @canvas.table([ [ @canvas.checkbox(drop: 4), text ] ], widths: [ 20, @canvas.width - 20 ]) do |table|
        table.cells.style(borders: [])
      end
    end

    def draw_notes(session)
      if session.guide
        @canvas.paragraph(session.guide[:summary])
        @canvas.paragraph(intensity(session.guide[:intensity]), label: Format.t("session.intensity"))
      end
      @canvas.paragraph(session.notes, label: Format.t("session.notes")) if session.notes
      @canvas.move_down(3) if session.guide || session.notes
    end

    def intensity(data)
      Format.t("session.intensity_value", label: data[:label], zone: data[:zone], min: data[:rpe_min], max: data[:rpe_max],
                                          description: data[:description])
    end

    # The notes' first lines, not all: long ones may go on overleaf.
    def note_height(session)
      (session.guide ? 45 : 0) + (session.notes ? 30 : 0)
    end

    def body(session)
      return exercises_table(session.exercises) if session.exercises.any?

      guide_table(session.guide[:blocks]) if session.guide
    end

    def exercises_table(exercises)
      header = [ "", *%w[name volume details rest].map { |key| Format.t("exercise.headers.#{key}") } ]
      rows = exercises.map do |exercise|
        [ @canvas.checkbox, name_cell(exercise), @canvas.escape(Format.volume(exercise)), @canvas.escape(details(exercise)),
          (exercise.rest_seconds.to_i.positive? ? Format.seconds(exercise.rest_seconds) : "") ]
      end
      @canvas.table([ header, *rows ], widths: EXERCISE_WIDTHS, header: true)
    end

    def name_cell(exercise)
      name = "<b>#{@canvas.escape(exercise.name)}</b>"
      exercise.notes ? "#{name}\n#{@canvas.escape(exercise.notes)}" : name
    end

    # «Peso (kg): 40 · RIR: 2»; the sets without reps are in their own column.
    def details(exercise)
      exercise.metrics.reject { |item| item[:key] == "sets" }.map { |item| "#{item[:label]}:\u00A0#{item[:value]}" }.join(" · ")
    end

    def guide_table(blocks)
      header = [ "", *%w[step minutes description].map { |key| Format.t("guide.headers.#{key}") } ]
      rows = blocks.map do |step|
        [ @canvas.checkbox, "<b>#{@canvas.escape(step[:title])}</b>", Format.minutes(step[:minutes]), @canvas.escape(step[:description]) ]
      end
      @canvas.table([ header, *rows ], widths: GUIDE_WIDTHS, header: true)
    end
  end
end
