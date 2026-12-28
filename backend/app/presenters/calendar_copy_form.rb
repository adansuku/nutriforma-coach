# frozen_string_literal: true

# The «Copiar semana a…» dialog of a client's calendar (NUTRI-053) and
# «Duplicar semana» (weeks = 1): the source range and where it goes, kept
# as submitted (Calendar::CopyRange validates it).
#
#   from / to   → the source range (the week shown)
#   target_mode → weeks (default: the next `weeks` weeks, one Monday each)
#                 | dates (the `dates` typed, up to DATE_INPUTS)
#   targets     → the start dates for the service
#   scope, mode → as sent (scope defaults to the calendar's filter)
class CalendarCopyForm
  TARGET_MODES = %w[weeks dates].freeze
  DATE_INPUTS = 4
  DAYS_IN_WEEK = 7

  attr_reader :from, :to, :target_mode, :weeks, :dates, :scope, :mode

  def initialize(params, week:, scope:)
    @from = params[:from].to_s.presence || week.first.iso8601
    @to = params[:to].to_s.presence || week.last.iso8601
    @target_mode = TARGET_MODES.include?(params[:target_mode].to_s) ? params[:target_mode].to_s : TARGET_MODES.first
    @weeks = params[:weeks].to_s.presence || "1"
    @dates = Array(params[:dates]).map(&:to_s).compact_blank.first(DATE_INPUTS)
    @scope = params[:scope].to_s.presence || scope
    @mode = params[:mode].to_s.presence || CalendarOperation::MODES.first
  end

  # "Las próximas N semanas": the source's start + 7, + 14… A bad number
  # gives no targets (the service answers invalid_targets).
  def targets
    return dates if target_mode == "dates"

    count = Integer(weeks, 10, exception: false).to_i
    return [] unless count.positive?

    start = Calendar::Params.date!(from)
    (1..[ count, Calendar::CopyRange::MAX_TARGETS + 1 ].min).map { |n| (start + (n * DAYS_IN_WEEK)).iso8601 }
  end

  def to_params
    { from: from, to: to, target_mode: target_mode, weeks: weeks, dates: dates, scope: scope, mode: mode }.compact_blank
  end
end
