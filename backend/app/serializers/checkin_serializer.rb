# frozen_string_literal: true

# Serializers for check-ins and adjustments (docs/03-api → /checkins).
class CheckinSerializer
  FIELDS = %i[id week date weight energy hunger sleep adherence workouts_done
              digest_bloating digest_transit rpe performance discomfort].freeze

  def self.call(checkin)
    FIELDS.index_with { |f| checkin.public_send(f) }
  end
end

class AdjustmentSerializer
  def self.call(adjustment)
    return nil if adjustment.nil?

    {
      id: adjustment.id, checkin_id: adjustment.checkin_id, date: adjustment.date,
      delta_kcal: adjustment.delta_kcal, delta_volume: adjustment.delta_volume,
      notes: adjustment.notes, rule: adjustment.rule
    }
  end
end
