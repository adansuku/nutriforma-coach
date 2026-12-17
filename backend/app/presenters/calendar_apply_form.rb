# frozen_string_literal: true

# The «Aplicar bloque» dialog of a client's calendar (NUTRI-053): what the
# coach picked, kept as submitted (the Calendar::ApplyBlock service
# validates it) so the form, its preview and the confirm step share it.
#
#   block_id, starts_on, weekdays, mode, meal_type → as sent
#   range  → once (default: the block laid once from starts_on) | week
#            (until the Sunday of starts_on's ISO week) | until (the `until`
#            date)
#   until_on → the service's `until_on` for the range (Calendar::Error
#            invalid_dates when «Hasta…» comes without a date)
#   to_params → the form's fields (hidden fields of the confirm step, the
#            «Volver» link)
class CalendarApplyForm
  RANGES = %w[once week until].freeze
  WEEKDAYS = (1..7).to_a.freeze

  attr_reader :block_id, :starts_on, :range, :until_date, :weekdays, :mode, :meal_type

  def initialize(params, default_date:)
    @block_id = params[:block_id].to_s.presence
    @starts_on = params[:starts_on].to_s.presence || default_date.iso8601
    @range = RANGES.include?(params[:range].to_s) ? params[:range].to_s : RANGES.first
    @until_date = params[:until].to_s.presence
    @weekdays = Array(params[:weekdays]).map(&:to_s).compact_blank
    @mode = params[:mode].to_s.presence || CalendarOperation::MODES.first
    @meal_type = params[:meal_type].to_s.presence
  end

  def until_on
    case range
    when "week" then Calendar::Params.date!(starts_on).end_of_week
    when "until" then @until_date || raise(Calendar::Error, :invalid_dates)
    end
  end

  def weekday?(day)
    weekdays.include?(day.to_s)
  end

  def to_params
    { block_id: block_id, starts_on: starts_on, range: range, until: until_date, weekdays: weekdays, mode: mode,
      meal_type: meal_type }.compact_blank
  end
end
