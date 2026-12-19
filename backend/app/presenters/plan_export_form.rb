# frozen_string_literal: true

# The «Exportar PDF» dialog (NUTRI-039): what the coach picked, kept as
# submitted (PlanPdf::Request validates it).
#
#   period    → week (Monday to Sunday of `today`'s week) | four_weeks (from
#               that Monday) | custom (the `from` and `to` typed). Left out
#               (the first opening, a retry link), the one its dates match.
#   from / to → as sent; by default `shown`, the range on the calendar
#   include   → as sent; by default the calendar's filter
#   dates     → [from, to] for PlanExports::Create: a preset is resolved here,
#               never in the browser
class PlanExportForm
  PERIOD_WEEKS = { "week" => 1, "four_weeks" => 4 }.freeze
  CUSTOM = "custom"
  PERIODS = [ *PERIOD_WEEKS.keys, CUSTOM ].freeze

  attr_reader :from, :to, :include, :period

  def initialize(params, shown:, include:, today: Time.zone.today)
    @today = today
    @from = (params[:from] || shown.first.iso8601).to_s
    @to = (params[:to] || shown.last.iso8601).to_s
    @include = (params[:include] || include).to_s
    @period = PERIODS.include?(params[:period]) ? params[:period] : matching_period
  end

  def dates
    preset(period) || [ from, to ]
  end

  # [first, last] Date of a preset, nil for custom dates.
  def preset(period)
    weeks = PERIOD_WEEKS[period]
    monday = @today.beginning_of_week
    [ monday, monday + (weeks * 7) - 1 ] if weeks
  end

  private

  def matching_period
    PERIOD_WEEKS.keys.find { |period| preset(period).map(&:iso8601) == [ from, to ] } || CUSTOM
  end
end
