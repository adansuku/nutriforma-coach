# frozen_string_literal: true

# Serializer for a measurement (docs/03-api → /measurements).
class MeasurementSerializer
  def self.call(measurement)
    {
      id: measurement.id, date: measurement.date, weight: measurement.weight,
      body_fat_pct: measurement.body_fat_pct, measurements: measurement.measurements,
      photo_url: measurement.photo_url
    }
  end
end
