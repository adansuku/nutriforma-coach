# frozen_string_literal: true

module Rules
  # Translates between calendar dates and plan days (NUTRI-023). The single
  # place that knows "day N of the plan is starts_on + (N - 1)" and which day
  # is today — the app only renders what the API returns.
  #
  # A plan covers one week: starts_on..starts_on + 6. Outside that window
  # there is no "today" in the plan (no `% 7` wrap): an old plan is
  # "finished", a future one "upcoming".
  #
  # Pure: `today` is passed in (the caller resolves it in the request's time
  # zone), so this is testable without Rails or the clock.
  class PlanCalendar
    LENGTH = 7

    attr_reader :starts_on, :today

    def initialize(starts_on:, today:)
      @starts_on = starts_on
      @today = today
    end

    # Calendar date of a plan day (1..7). Nil for a day-less row.
    def date_for(day)
      return nil if day.nil?

      starts_on + (day - 1)
    end

    def ends_on
      starts_on + (LENGTH - 1)
    end

    # Plan day that falls on `today` (1..7), or nil outside the plan's week.
    def today_day
      return nil unless period == "current"

      (today - starts_on).to_i + 1
    end

    # "upcoming" before starts_on, "finished" after ends_on, else "current".
    def period
      return "upcoming" if today < starts_on
      return "finished" if today > ends_on

      "current"
    end

    # The 7 days of the plan: [{ day:, date: }].
    def days
      (1..LENGTH).map { |day| { day: day, date: date_for(day) } }
    end

    # The 7 days with explicit rest: a day without a session is
    # `rest: true, session_id: nil`. session_ids_by_day: { day => session_id }.
    def training_days(session_ids_by_day)
      days.map do |entry|
        session_id = session_ids_by_day[entry[:day]]
        entry.merge(rest: session_id.nil?, session_id: session_id)
      end
    end
  end
end
