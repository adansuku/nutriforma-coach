# frozen_string_literal: true

require "date"

module Rules
  # Streak and weekly compliance (NUTRI-025). PROVISIONAL rule, pending
  # validation with the expert partner (docs/05-reglas/motor-reglas.md §3.5).
  #
  # Pure PORO: it receives per-date facts and today's date, no Rails.
  #   facts: [{ date:, sessions_planned:, sessions_done:, meals_planned:, meals_done: }]
  #   (sessions are non-rest ones; a date without facts has no plan)
  #
  # Day status:
  #   training day (>= 1 session)  fulfilled when all sessions are done
  #   nutrition day (only meals)   fulfilled when >= MIN_MEALS meals are done
  #                                (all of them if fewer are planned)
  #   no plan                      none (neutral: neither counts nor breaks)
  #   not fulfilled: future after today, pending today, missed before today
  class Compliance
    MIN_MEALS = 2
    WEEKS = 8
    # Cap of the streak: it outlives the WEEKS window (which slides a whole
    # week every Monday, so it must never be what ends a streak).
    STREAK_DAYS = 365

    def initialize(facts:, today:)
      @today = today
      @facts = facts.to_h { |fact| [ fact[:date], fact ] }
    end

    def call
      weeks = build_weeks
      {
        streak: streak,
        week: weeks.last[:days].map { |day| { date: day[:date], status: day[:status] } },
        weeks: weeks.map { |week| week.except(:days) },
        workouts_done: weeks.sum { |week| week[:workouts_done] },
        has_data: weeks.any? { |week| week[:days].any? { |day| day[:status] != :none } }
      }
    end

    # First day of the window: Monday of the oldest of the WEEKS weeks.
    def window_start
      current_week_start - (WEEKS - 1) * 7
    end

    # Oldest date a streak can reach.
    def streak_start
      @today - (STREAK_DAYS - 1)
    end

    # No missed day in the window: the streak may have started before it, so
    # older facts are needed to count it.
    def streak_beyond_window?
      (window_start..@today).none? { |date| status(date) == :missed }
    end

    def status(date)
      fact = @facts[date]
      return :none unless fact && planned?(fact)
      return :fulfilled if fulfilled?(fact)

      if date > @today then :future
      elsif date == @today then :pending
      else :missed
      end
    end

    private

    def current_week_start
      @today - (@today.cwday - 1)
    end

    def planned?(fact)
      fact[:sessions_planned].to_i.positive? || fact[:meals_planned].to_i.positive?
    end

    def fulfilled?(fact)
      if fact[:sessions_planned].to_i.positive?
        fact[:sessions_done].to_i >= fact[:sessions_planned]
      else
        fact[:meals_done].to_i >= [ MIN_MEALS, fact[:meals_planned] ].min
      end
    end

    def build_weeks
      Array.new(WEEKS) do |index|
        start = window_start + index * 7
        days = (start..start + 6).map { |date| { date: date, status: status(date) } }
        week_summary(start, days)
      end
    end

    def week_summary(start, days)
      # Planned days still open (future or pending today) are not counted.
      counted = days.select { |day| %i[fulfilled missed].include?(day[:status]) }
      fulfilled = counted.count { |day| day[:status] == :fulfilled }
      facts = days.filter_map { |day| @facts[day[:date]] }
      {
        week_start: start, planned_days: counted.size, fulfilled_days: fulfilled,
        percent: counted.empty? ? nil : (fulfilled * 100.0 / counted.size).round,
        workouts_planned: facts.sum { |fact| fact[:sessions_planned].to_i },
        workouts_done: facts.sum { |fact| fact[:sessions_done].to_i },
        days: days
      }
    end

    # Consecutive fulfilled days ending today (or yesterday while today is
    # pending); `none` days are transparent, a `missed` day stops it.
    def streak
      count = 0
      date = @today
      while date >= streak_start
        case status(date)
        when :fulfilled then count += 1
        when :missed then break
        end
        date -= 1
      end
      count
    end
  end
end
