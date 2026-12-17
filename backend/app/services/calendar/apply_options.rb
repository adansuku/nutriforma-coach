# frozen_string_literal: true

module Calendar
  # The validated options of applying a block (NUTRI-048):
  #   starts_on  → first date (Date or "YYYY-MM-DD"), required;
  #   until_on   → last date, inclusive (optional: without it the block is
  #                laid once);
  #   weekdays   → ISO days 1..7 to keep (optional, none = every day);
  #   mode       → replace (default) | append;
  #   meal_type  → type for the rows of a `meal` block (optional).
  # Bad values raise Calendar::Error (invalid_dates, invalid_weekdays,
  # invalid_mode, invalid_meal_type). Stored in the operation payload
  # (`to_payload`) so a reapply repeats them (`from_payload`).
  ApplyOptions = Data.define(:starts_on, :until_on, :weekdays, :mode, :meal_type) do
    def self.parse(starts_on:, until_on: nil, weekdays: nil, mode: nil, meal_type: nil)
      new(starts_on: date!(starts_on), until_on: until_on.blank? ? nil : date!(until_on),
          weekdays: weekdays!(weekdays), mode: mode!(mode), meal_type: meal_type!(meal_type))
    end

    def self.from_payload(payload)
      payload = payload.to_h
      parse(starts_on: payload["starts_on"], until_on: payload["until"], weekdays: payload["weekdays"],
            mode: payload["mode"], meal_type: payload["meal_type"])
    end

    def self.date!(value)
      return value if value.is_a?(Date)

      Date.iso8601(value.to_s)
    rescue Date::Error
      raise Error, :invalid_dates
    end

    def self.weekdays!(value)
      return nil if value.blank?

      days = Array(value).map { |day| day.is_a?(Integer) ? day : Integer(day.to_s, 10, exception: false) }
      raise Error, :invalid_weekdays unless days.all? { |day| day.is_a?(Integer) && day.between?(1, 7) }

      days.uniq.sort
    end

    def self.mode!(value)
      return "replace" if value.blank?
      raise Error, :invalid_mode unless CalendarOperation::MODES.include?(value.to_s)

      value.to_s
    end

    def self.meal_type!(value)
      return nil if value.blank?
      raise Error, :invalid_meal_type unless Meal::TYPES.include?(value.to_s)

      value.to_s
    end
    private_class_method :date!, :weekdays!, :mode!, :meal_type!

    def replace?
      mode == "replace"
    end

    def to_payload
      { "starts_on" => starts_on.iso8601, "until" => until_on&.iso8601, "weekdays" => weekdays,
        "mode" => mode, "meal_type" => meal_type }
    end
  end
end
