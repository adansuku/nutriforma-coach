# frozen_string_literal: true

# The extra prescription of a session exercise as ready-to-paint items
# [{ key, label, value }] (NUTRI-054): the app computes and translates
# nothing. sets / reps / rest_seconds are painted by the app, so only `sets`
# without reps is included. A column wins over the sport metric of the same
# meaning.
class PrescriptionSerializer
  SKIPPED_METRICS = %w[sets reps rest_seconds].freeze
  # column => metrics it replaces
  COLUMN_METRICS = {
    rounds: %w[rounds], duration_seconds: %w[duration_minutes work_seconds], distance_m: %w[distance_m], rpe: %w[rpe]
  }.freeze

  # sport_metrics: metrics of the session's sport, nil without one.
  def initialize(sport_metrics)
    @unit = Backoffice::Panel::BlocksHelper.duration_unit(sport_metrics)
  end

  def call(row)
    [
      (item("sets", row.sets) if row.reps.blank?),
      item("rounds", row.rounds),
      duration(row.duration_seconds),
      item("distance_m", row.distance_m),
      item("intensity", row.intensity, label: I18n.t("prescription.intensity")),
      item("rpe", row.rpe),
      *metric_items(row)
    ].compact
  end

  private

  def item(key, value, label: I18n.t("sports.metrics.#{key}"))
    text = format(value)
    text && { key: key, label: label, value: text }
  end

  # In the unit of the block editor; less than a minute is read in seconds.
  def duration(seconds)
    return if seconds.nil?

    unit = seconds < 60 ? "seconds" : @unit
    key = unit == "seconds" ? "work_seconds" : "duration_minutes"
    item(key, Backoffice::Panel::BlocksHelper.duration_value(seconds, unit))
  end

  def metric_items(row)
    metrics = row.metrics.is_a?(Hash) ? row.metrics : {}
    replaced = COLUMN_METRICS.reject { |column, _| row.public_send(column).nil? }.values.flatten
    (Sport::METRICS - SKIPPED_METRICS - replaced).map { |key| item(key, metrics[key]) }
  end

  def format(value)
    case value
    when Numeric then ActiveSupport::NumberHelper.number_to_rounded(value, precision: 2, strip_insignificant_zeros: true)
    when String then value.strip.presence
    end
  end
end
