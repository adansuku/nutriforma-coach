# frozen_string_literal: true

# An in-app notice of one athlete (NUTRI-029). The backend stores the kind and
# a payload; the client owns the texts. Created only through Notices::Create.
# See docs/02-datos/esquema-bd.md → NOTICE.
class Notice < ApplicationRecord
  KINDS = %w[
    plan_generated checkin_processed checkin_in_review checkin_reviewed
    plan_adjusted_injury checkin_pending
  ].freeze
  LIST_LIMIT = 50

  belongs_to :user

  validates :kind, inclusion: { in: KINDS }

  scope :unread, -> { where(read_at: nil) }
  scope :latest, -> { order(created_at: :desc, id: :desc) }

  def read?
    read_at.present?
  end

  def mark_read!
    update!(read_at: Time.current) unless read?
  end
end
