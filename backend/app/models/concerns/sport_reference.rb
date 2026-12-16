# frozen_string_literal: true

# A record whose `sport` column references the sports catalog by key
# (NUTRI-049): Exercise and Profile. Only an unknown value fails, and only
# when `sport` changes — a row keeping a sport that was later deactivated
# must not block unrelated updates.
module SportReference
  extend ActiveSupport::Concern

  included do
    validate :sport_must_be_known, if: -> { sport.present? && will_save_change_to_sport? }
  end

  # i18n display name of the sport (nil when there is none).
  def sport_name
    Sport.name_for(sport) if sport.present?
  end

  private

  def sport_must_be_known
    errors.add(:sport, :inclusion, value: sport) unless Sport.active.exists?(key: sport)
  end
end
