# frozen_string_literal: true

# Invitation to join an organization as coach or assistant (NUTRI-043).
# The token is the secret the invitee uses to join; the row is kept after
# acceptance or revocation as an audit trail.
class Invitation < ApplicationRecord
  ROLES = %w[coach assistant].freeze
  TTL = 7.days

  belongs_to :organization
  # Optional (NUTRI-075): staff in support mode invite with no User behind
  # (the support event records the admin).
  belongs_to :invited_by, class_name: "User", optional: true, inverse_of: :sent_invitations
  belongs_to :accepted_by, class_name: "User", optional: true, inverse_of: :accepted_invitations

  has_secure_token :token

  normalizes :email, with: ->(email) { email.strip.downcase }

  attribute :expires_at, :datetime, default: -> { TTL.from_now }

  validates :email, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :role, inclusion: { in: ROLES }

  scope :pending, -> { where(accepted_at: nil, revoked_at: nil).where("invitations.expires_at > ?", Time.current) }

  # pending | accepted | revoked | expired
  def status
    return "accepted" if accepted_at
    return "revoked" if revoked_at
    return "expired" if expires_at <= Time.current

    "pending"
  end

  def pending?
    status == "pending"
  end

  # Raises ActiveRecord::RecordInvalid (→ 422) with the reason when the
  # invitation can no longer be used: expired, revoked or already accepted.
  def ensure_pending!
    return if pending?

    errors.add(:base, status.to_sym)
    raise ActiveRecord::RecordInvalid, self
  end

  def revoke!
    ensure_pending!
    update!(revoked_at: Time.current)
  end
end
