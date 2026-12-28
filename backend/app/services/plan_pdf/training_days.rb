# frozen_string_literal: true

module PlanPdf
  # The training part of each printed day (NUTRI-039). Exercises carry the
  # metrics of the session's sport (PrescriptionSerializer) and an engine run
  # without exercises its guide (RunSessionGuideSerializer), as in the app.
  class TrainingDays
    def initialize(items)
      @items = items
    end

    def on(date)
      sessions = by_date.fetch(date, []).reject { |session| session.type == "rest" }
      Content::TrainingDay.new(sessions: sessions.map { |record| session(record, date) },
                               planned: @items.training_plans.on(date).present?)
    end

    private

    def by_date
      @by_date ||= sessions.group_by { |session| session.read_attribute("on_date") }
    end

    def sessions
      @sessions ||= @items.sessions.tap do |records|
        ActiveRecord::Associations::Preloader.new(records: records, associations: { session_exercises: :exercise }).call
      end
    end

    def session(record, date)
      prescription = prescriptions.fetch(record.sport)
      Content::Session.new(
        name: record.name.presence, type: type_label(record.type), sport: record.sport.presence && Sport.name_for(record.sport),
        duration_minutes: record.duration_minutes, notes: record.notes.presence,
        exercises: record.session_exercises.map { |row| exercise(row, prescription) }, guide: guides.call(record, date: date)
      )
    end

    def exercise(row, prescription)
      Content::Exercise.new(name: row.exercise.name, sets: row.sets, reps: row.reps.presence, metrics: prescription.call(row),
                            rest_seconds: row.rest_seconds, notes: row.notes.presence)
    end

    # A sport's vocabulary, else the engine's own types (mixed).
    def type_label(type)
      return if type.blank?

      I18n.t("sports.session_types.#{type}", default: [ :"plan_pdf.session_types.#{type}", type.humanize ])
    end

    def prescriptions
      @prescriptions ||= TrainingPlanSerializer.prescriptions_by_sport(sessions)
    end

    # It only reads the plan's owner (level, goal phases), so one instance
    # serves every plan and loads them once.
    def guides
      @guides ||= RunSessionGuideSerializer.new(@items.training_plans.any || sessions.first.training_plan)
    end
  end
end
