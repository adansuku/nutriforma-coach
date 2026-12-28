# frozen_string_literal: true

# The coach <-> client link (NUTRI-044). The row is also the client
# invitation: `invited` (client_id null, the code is valid until expires_at)
# → `active` (a user accepted the code) → `archived` (revoked invitation,
# archived by the coach or unlinked by the client). Archived rows are kept
# as history. A client has at most one active link (partial unique index).
class CoachClient < ApplicationRecord
  STATUSES = %w[invited active archived].freeze
  DEFAULT_LIST_STATUSES = %w[invited active].freeze
  TTL = 7.days
  CODE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
  CODE_LENGTH = 8
  INVITE_URL_PREFIX = "nutriforma://join/"

  belongs_to :organization
  belongs_to :coach, class_name: "User", inverse_of: :coached_clients
  belongs_to :client, class_name: "User", optional: true, inverse_of: :coach_links
  # Nullable so the link survives the inviter deleting their account.
  belongs_to :invited_by, class_name: "User", optional: true, inverse_of: :sent_client_invitations
  has_many :coach_client_assistants, dependent: :destroy
  has_many :assistants, through: :coach_client_assistants
  # The 1:1 conversation of the link (NUTRI-060); history stays with the link.
  has_one :conversation, dependent: :destroy
  # PDFs of the client's plan (NUTRI-039). Destroyed through Rails, not only by
  # the FK cascade, so their files are purged too.
  has_many :plan_exports, dependent: :destroy

  # Staff in support mode (NUTRI-075) invite with no User behind: the link
  # has no inviter (the SupportEvent records the admin).
  attribute :invited_by_staff, :boolean, default: false

  normalizes :email, with: ->(email) { email.strip.downcase.presence }

  attribute :expires_at, :datetime, default: -> { TTL.from_now }

  validates :status, inclusion: { in: STATUSES }
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_nil: true
  validates :engine_plans, inclusion: { in: [ true, false ] }
  validates :client, presence: true, if: :active?
  validates :invited_by, presence: true, on: :create, unless: :invited_by_staff

  before_validation :assign_code, on: :create

  scope :invited, -> { where(status: "invited") }
  scope :active, -> { where(status: "active") }
  scope :archived, -> { where(status: "archived") }
  scope :pending, -> { invited.where("coach_clients.expires_at > ?", Time.current) }

  # Random code from an alphabet without look-alikes (0/O, 1/I).
  def self.generate_code
    Array.new(CODE_LENGTH) { CODE_ALPHABET[SecureRandom.random_number(CODE_ALPHABET.length)] }.join
  end

  # `?status=invited,active` of the clients list: unknown values are ignored;
  # none left means the default list.
  def self.statuses_from_param(value)
    (value.to_s.split(",").map(&:strip) & STATUSES).presence || DEFAULT_LIST_STATUSES
  end

  STATUSES.each do |value|
    define_method(:"#{value}?") { status == value }
  end

  def expired?
    invited? && expires_at <= Time.current
  end

  # Status shown in the public preview of a code: `expired` is derived.
  def display_status
    expired? ? "expired" : status
  end

  # How a signed-in viewer of the code relates to the invitation (NUTRI-105):
  # "own" (its coach), "member" (of its organization) or nil. Neither can
  # accept it.
  def viewer_relation(user)
    return if user.nil?
    return "own" if user.id == coach_id

    "member" if user.role_in(organization)
  end

  def invite_url
    "#{INVITE_URL_PREFIX}#{code}"
  end

  # Raises ActiveRecord::RecordInvalid (→ 422) with an i18n'd base error.
  def reject!(reason)
    errors.add(:base, reason)
    raise ActiveRecord::RecordInvalid, self
  end

  private

  def assign_code
    return if code.present?

    self.code = loop do
      candidate = self.class.generate_code
      break candidate unless self.class.exists?(code: candidate)
    end
  end
end
