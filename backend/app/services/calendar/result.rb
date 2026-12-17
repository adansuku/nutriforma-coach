# frozen_string_literal: true

module Calendar
  # What a calendar service returns (NUTRI-048): the CalendarOperation it
  # wrote (nil for a dry run) and its report (a Hash, see each service).
  Result = Data.define(:operation, :report)
end
