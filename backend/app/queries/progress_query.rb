# frozen_string_literal: true

# Builds the time series for the progress screen (docs/03-api → /progress):
# weight, adherence, performance, energy from check-ins and measurements.
class ProgressQuery
  def initialize(user)
    @user = user
  end

  def call(from: nil, to: nil)
    checkins = filter(@user.checkins, from, to).order(:date)
    measurements = filter(@user.measurements, from, to).order(:date)

    {
      weight: series(measurements, :date, :weight),
      adherence: series(checkins, :date, :adherence),
      performance: series(checkins, :date, :performance),
      energy: series(checkins, :date, :energy)
    }
  end

  private

  def filter(relation, from, to)
    relation = relation.where(date: from..) if from.present?
    relation = relation.where(date: ..to) if to.present?
    relation
  end

  def series(records, date_field, value_field)
    records.filter_map do |r|
      value = r.public_send(value_field)
      next if value.nil?

      { date: r.public_send(date_field), value: value }
    end
  end
end
