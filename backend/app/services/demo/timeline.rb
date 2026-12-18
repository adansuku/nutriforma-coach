# frozen_string_literal: true

module Demo
  # The calendar the history is laid on: WEEKS consecutive weeks ending
  # with the current one (week 6 starts on this week's Monday). `at` moves the
  # clock to a past moment (never beyond the real now) so rows are created
  # "back then".
  class Timeline
    WEEKS = 6

    attr_reader :today, :now, :weeks

    def initialize(clock, weeks: WEEKS, now: Time.current)
      @clock = clock
      @weeks = weeks
      @now = now
      @today = now.to_date
    end

    def week_start(number)
      @today.beginning_of_week + ((number - @weeks) * 7)
    end

    def at(date_or_time, hour = nil)
      time = date_or_time.is_a?(Date) ? date_or_time.in_time_zone.change(hour: hour || 12) : date_or_time
      @clock.at([ time, @now ].min)
    end

    def reset
      @clock.reset
    end
  end
end
