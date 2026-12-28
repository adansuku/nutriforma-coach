# frozen_string_literal: true

module Calendar
  # The dates a calendar page shows (NUTRI-053). Pure Ruby.
  #
  #   week  → the ISO week (Monday to Sunday) containing `date`;
  #   month → the ISO weeks covering the month of `date` (28 to 42 days).
  #
  #   from / to      → first and last date shown
  #   weeks          → the dates in rows of 7 (Monday first)
  #   previous_date  → a date of the previous week / month (its first day)
  #   next_date      → a date of the next week / month
  #   in_month?(day) → the day belongs to the month shown (always true for a week)
  class ViewRange
    VIEWS = %w[week month].freeze
    DEFAULT_VIEW = "week"

    attr_reader :view, :date

    def self.view(value)
      VIEWS.include?(value.to_s) ? value.to_s : DEFAULT_VIEW
    end

    def initialize(view:, date:)
      @view = self.class.view(view)
      @date = date
    end

    def month?
      @view == "month"
    end

    def from
      @from ||= monday_of(month? ? first_of_month : @date)
    end

    def to
      @to ||= month? ? monday_of(last_of_month) + 6 : from + 6
    end

    def weeks
      (from..to).each_slice(7).to_a
    end

    def previous_date
      month? ? first_of_month.prev_month : from - 7
    end

    def next_date
      month? ? first_of_month.next_month : from + 7
    end

    def in_month?(day)
      !month? || (day.month == @date.month && day.year == @date.year)
    end

    private

    def monday_of(day)
      day - (day.cwday - 1)
    end

    def first_of_month
      Date.new(@date.year, @date.month, 1)
    end

    def last_of_month
      first_of_month.next_month - 1
    end
  end
end
