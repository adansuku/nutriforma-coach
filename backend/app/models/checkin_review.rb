# frozen_string_literal: true

# The coach's review of a coached client's check-in (NUTRI-061). The row
# keeps the engine's proposal (same units as Adjustment: delta_kcal percent
# points, delta_volume a fraction); what was actually applied lives in the
# check-in's Adjustment. See docs/02-datos/esquema-bd.md → CHECKIN_REVIEW.
class CheckinReview < ApplicationRecord
  STATUSES = %w[proposed applied modified discarded superseded].freeze
  DECIDED_STATUSES = %w[applied modified discarded].freeze
  COMMENT_MAX_LENGTH = 1000

  belongs_to :checkin
  belongs_to :coach_client
  # Null for the staff in support mode and for the automatic discard on unlink.
  belongs_to :decided_by, class_name: "User", optional: true
  belongs_to :calendar_operation, optional: true

  validates :status, inclusion: { in: STATUSES }
  validates :comment, length: { maximum: COMMENT_MAX_LENGTH }

  scope :proposed, -> { where(status: "proposed") }
  scope :decided, -> { where(status: DECIDED_STATUSES) }
  # All the reviews of one client, whatever the link.
  scope :of_client, ->(user_id) { where(checkin_id: Checkin.where(user_id: user_id).select(:id)) }

  STATUSES.each do |value|
    define_method(:"#{value}?") { status == value }
  end

  # Whether the engine proposed any change (a review is also opened when it
  # didn't, so the coach can comment).
  def proposal?
    rule.present?
  end
end
