# frozen_string_literal: true

module Calendar
  # Parsing of the values every calendar request shares (NUTRI-048). Bad
  # values raise Calendar::Error with the code the client can act on.
  #   date!(value)       → Date from a Date or "YYYY-MM-DD" (invalid_dates)
  #   optional_date!     → nil for a blank value, else date!
  #   mode!(value)       → "replace" (default) | "append" (invalid_mode)
  #   scope!(value)      → "all" (default) | "training" | "nutrition"
  #                        (invalid_scope)
  module Params
    SCOPES = %w[all training nutrition].freeze

    module_function

    def date!(value)
      return value if value.is_a?(Date)

      Date.iso8601(value.to_s)
    rescue Date::Error
      raise Error, :invalid_dates
    end

    def optional_date!(value)
      value.blank? ? nil : date!(value)
    end

    def mode!(value)
      return "replace" if value.blank?
      raise Error, :invalid_mode unless CalendarOperation::MODES.include?(value.to_s)

      value.to_s
    end

    def scope!(value)
      return "all" if value.blank?
      raise Error, :invalid_scope unless SCOPES.include?(value.to_s)

      value.to_s
    end

    # Which item kinds a scope covers: [:session, :meal] for "all".
    def kinds(scope)
      { "all" => %i[session meal], "training" => %i[session], "nutrition" => %i[meal] }.fetch(scope)
    end
  end
end
