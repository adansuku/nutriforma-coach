# frozen_string_literal: true

module PlanPdf
  # What a PDF covers (NUTRI-039): two dates, both included, and which part of
  # the plan. `parse!` takes raw request values of any type and raises
  # PlanPdf::Error on a bad one.
  #
  #   today: → missing dates default to the week of that day (Monday, and six
  #            days after `from`); without it (the panel) they are required.
  class Request < Data.define(:from, :to, :include)
    INCLUDES = %w[all training nutrition].freeze
    ISO_DATE = /\A\d{4}-\d{2}-\d{2}\z/
    YEARS = (2000..2100)

    def self.parse!(from:, to:, include:, max_days:, today: nil)
      from = date!(from, default: today&.beginning_of_week)
      to = date!(to, default: today && (from + 6))
      raise Error, :to_before_from if to < from
      raise Error.new(:range_too_long, max_days: max_days) if (to - from).to_i + 1 > max_days

      new(from: from, to: to, include: include!(include))
    end

    def self.date!(value, default:)
      return value if value.is_a?(Date)
      return default if default && value.blank?
      raise Error, :invalid_dates unless value.is_a?(String) && ISO_DATE.match?(value)

      date = Date.iso8601(value)
      YEARS.cover?(date.year) ? date : raise(Error, :invalid_dates)
    rescue Date::Error
      raise Error, :invalid_dates
    end

    def self.include!(value)
      return "all" if value.blank?

      INCLUDES.include?(value) ? value : raise(Error, :invalid_include)
    end
    private_class_method :date!, :include!

    def days = (to - from).to_i + 1
    def training? = include != "nutrition"
    def nutrition? = include != "training"
  end
end
