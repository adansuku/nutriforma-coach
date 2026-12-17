# frozen_string_literal: true

module Calendar
  # Decides which 7-day plan window a date goes to (NUTRI-048). Pure Ruby:
  # it receives the `starts_on` of the client's plans and never loads them.
  #
  #   window_start(date) →
  #     1. the start of an existing window of this type that covers the date
  #        (the latest one when engine plans overlap);
  #     2. else the start of the window holding the date on the 7-day grid
  #        anchored on the latest window of this type;
  #     3. else anchored on the latest window of the other type (training
  #        and nutrition weeks line up);
  #     4. else the ISO Monday of the date.
  # The grid extends both ways: a date before the anchor works too.
  class WeekGrid
    LENGTH = 7

    def initialize(starts_ons:, fallback_starts_ons: [])
      @starts_ons = starts_ons.compact.uniq
      @fallback_starts_ons = fallback_starts_ons.compact
    end

    def window_start(date)
      covering(date) || on_grid(date, anchor)
    end

    def covering(date)
      @starts_ons.select { |start| start <= date && date <= start + (LENGTH - 1) }.max
    end

    private

    def anchor
      @starts_ons.max || @fallback_starts_ons.max
    end

    def on_grid(date, anchor)
      return date - (date.cwday - 1) if anchor.nil?

      date - ((date - anchor).to_i % LENGTH)
    end
  end
end
