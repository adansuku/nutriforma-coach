# frozen_string_literal: true

# An in-app notice of one athlete (NUTRI-029). The backend stores the kind and
# a payload; the client owns the texts. Created only through Notices::Create (or Notify, which
# also honours the user's preferences and sends the email).
# See docs/02-datos/esquema-bd.md → NOTICE.
class Notice < ApplicationRecord
  # Athlete kinds (NUTRI-029) and the coach ones (NUTRI-059); see NotificationCatalog.
  KINDS = NotificationCatalog::NOTICE_KINDS
  LIST_LIMIT = 50

  belongs_to :user

  validates :kind, inclusion: { in: KINDS }

  scope :unread, -> { where(read_at: nil) }
  scope :latest, -> { order(created_at: :desc, id: :desc) }
  # A user can be a coach and also a client of another coach: the athlete app
  # lists the athlete kinds and the coach panel the coach ones (NUTRI-059).
  scope :for_athlete, -> { where(kind: NotificationCatalog::ATHLETE_KINDS) }
  scope :for_coach, -> { where(kind: NotificationCatalog::COACH_KINDS) }

  def read?
    read_at.present?
  end

  def mark_read!
    update!(read_at: Time.current) unless read?
  end
end
