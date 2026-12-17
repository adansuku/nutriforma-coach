# frozen_string_literal: true

module Calendar
  # Lays a block's expanded entries on real dates (NUTRI-048). Pure Ruby.
  #
  # `entries` are hashes with a `day_offset` (Blocks::Schedule#leaves);
  # each comes back merged with its `date` and `repetition` (0..).
  #   - without `until_on`, the block is laid once from `starts_on`;
  #   - with `until_on` (inclusive), it repeats every `length_days` while a
  #     repetition starts on or before it, and entries after it are cut;
  #   - `weekdays` (ISO 1 = Monday .. 7 = Sunday) keeps only entries on
  #     those days.
  # An empty program (length 0) lays nothing. A span longer than
  # MAX_SPAN_DAYS, or `until_on` before `starts_on`, raises InvalidRange
  # with a `reason` (:span_too_long, :until_before_start).
  class Tiling
    MAX_SPAN_DAYS = 364

    class InvalidRange < StandardError
      attr_reader :reason

      def initialize(reason)
        @reason = reason
        super(reason.to_s)
      end
    end

    attr_reader :starts_on

    def initialize(entries:, length_days:, starts_on:, until_on: nil, weekdays: nil)
      @entries = entries
      @length_days = length_days
      @starts_on = starts_on
      @until_on = until_on
      @weekdays = weekdays
      validate!
    end

    # Last day of the range: `until_on`, else the end of one repetition.
    def ends_on
      @until_on || (starts_on + ([ @length_days, 1 ].max - 1))
    end

    def dated_entries
      @dated_entries ||= repetitions.flat_map do |repetition|
        first_day = starts_on + (repetition * @length_days)
        @entries.filter_map do |entry|
          date = first_day + entry[:day_offset]
          entry.merge(date: date, repetition: repetition) if keep?(date)
        end
      end
    end

    private

    def validate!
      raise InvalidRange, :until_before_start if @until_on && @until_on < starts_on
      raise InvalidRange, :span_too_long if (ends_on - starts_on).to_i + 1 > MAX_SPAN_DAYS
    end

    def repetitions
      return [] if @length_days.to_i <= 0
      return [ 0 ] if @until_on.nil?

      (0..((@until_on - starts_on).to_i / @length_days)).to_a
    end

    def keep?(date)
      (@until_on.nil? || date <= @until_on) && (@weekdays.nil? || @weekdays.include?(date.cwday))
    end
  end
end
