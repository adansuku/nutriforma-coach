# frozen_string_literal: true

# Date-bound goal (e.g. "10K on 2026-08-30"). Superset of the generic,
# dateless PROFILE.goal — a profile can have zero or more of these.
# See docs/02-datos/esquema-bd.md → GOAL.
class Goal < ApplicationRecord
  belongs_to :profile
  has_many :phases, dependent: :destroy

  STATUSES = %w[active completed abandoned].freeze

  validates :target_date, presence: true
  validate :target_date_must_be_future
  validates :status, inclusion: { in: STATUSES }, allow_nil: true

  private

  def target_date_must_be_future
    return if target_date.blank? || target_date > Date.current

    errors.add(:target_date, :not_future)
  end
end
