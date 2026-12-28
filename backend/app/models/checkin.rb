# frozen_string_literal: true

# Weekly user feedback. Input to the rules engine's adjustment logic.
# See docs/02-datos/esquema-bd.md → CHECKIN.
class Checkin < ApplicationRecord
  belongs_to :user
  has_one :adjustment, dependent: :destroy
  # Only for check-ins of a coached client (NUTRI-061).
  has_one :review, class_name: "CheckinReview", dependent: :destroy

  REQUIRED_SCALES = %i[energy hunger sleep adherence].freeze

  validates :week, presence: true
  validates(*REQUIRED_SCALES, inclusion: { in: 1..5 }, allow_nil: true)
end
