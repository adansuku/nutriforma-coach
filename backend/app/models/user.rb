# frozen_string_literal: true

# End-user account (mobile app). Authenticates via JWT.
# Kept separate from Profile on purpose: the profile evolves without
# touching the account. See docs/02-datos/esquema-bd.md → USER.
class User < ApplicationRecord
  include Devise::JWT::RevocationStrategies::JTIMatcher

  devise :database_authenticatable, :registerable,
         :recoverable, :validatable,
         :jwt_authenticatable, jwt_revocation_strategy: self

  has_one :profile, dependent: :destroy
  has_many :training_plans, dependent: :destroy
  has_many :nutrition_plans, dependent: :destroy
  has_many :checkins, dependent: :destroy
  has_many :measurements, dependent: :destroy
  has_many :substitutions, dependent: :destroy
  has_many :completions, dependent: :destroy
  has_many :session_feedbacks, dependent: :delete_all
  has_many :notices, dependent: :delete_all
  has_many :notification_preferences, dependent: :delete_all
  has_many :notification_deliveries, dependent: :delete_all
  # Library favorites (NUTRI-045), per user. Library items and blocks
  # (NUTRI-046) the user created keep existing with `created_by_id` nulled
  # by the FK.
  has_many :library_favorites, dependent: :destroy
  # NUTRI-048: the calendar log of this client goes with the account (the
  # rows they wrote are already gone with the plans); as the coach who ran
  # an operation, the FK nulls performed_by.
  has_many :calendar_operations, foreign_key: :client_id, inverse_of: :client, dependent: :delete_all

  # Coach platform (NUTRI-043): organizations the user belongs to, and the
  # member invitations they sent or accepted.
  has_many :memberships, dependent: :destroy
  has_many :organizations, through: :memberships
  has_many :sent_invitations, class_name: "Invitation", foreign_key: :invited_by_id,
                              inverse_of: :invited_by, dependent: :destroy
  has_many :accepted_invitations, class_name: "Invitation", foreign_key: :accepted_by_id,
                                  inverse_of: :accepted_by, dependent: :nullify

  # Coach <-> client links (NUTRI-044). Deleting the account removes the
  # links where the user is the coach or the client and the assistant
  # assignments; links the user only invited keep existing.
  has_many :coached_clients, class_name: "CoachClient", foreign_key: :coach_id,
                             inverse_of: :coach, dependent: :destroy
  has_many :coach_links, class_name: "CoachClient", foreign_key: :client_id,
                         inverse_of: :client, dependent: :destroy
  has_many :sent_client_invitations, class_name: "CoachClient", foreign_key: :invited_by_id,
                                     inverse_of: :invited_by, dependent: :nullify
  has_many :client_assignments, class_name: "CoachClientAssistant", foreign_key: :assistant_id,
                                inverse_of: :assistant, dependent: :destroy

  SUBSCRIPTIONS = %w[free pro elite].freeze
  validates :subscription, inclusion: { in: SUBSCRIPTIONS }

  # Medical-notice acceptance (NUTRI-034): within the column's 4-byte integer,
  # so a bad value is a 422 and not a database range error.
  DISCLAIMER_VERSIONS = (1..2_147_483_647)
  validates :disclaimer_version, numericality: { only_integer: true, in: DISCLAIMER_VERSIONS }, allow_nil: true

  # `coach` marks a professional account (registered as a coach or joined an
  # organization through an invitation). Both values are self-assignable at
  # registration; organization roles live in Membership.
  ROLES = %w[athlete coach].freeze
  validates :role, inclusion: { in: ROLES }

  def coach?
    role == "coach"
  end

  # Whether the user gets the coach's notification kinds: a coach account or a
  # member of an organization (NUTRI-059).
  def coach_notifications?
    coach? || memberships.exists?
  end

  # Role of the user's membership in `organization` (owner | coach |
  # assistant), nil when not a member. Same interface as SupportActor, so
  # organization policies ask either one (NUTRI-075).
  def role_in(organization)
    return if organization.nil?

    memberships.find_by(organization_id: organization.id)&.role
  end

  # [[organization_id, role]] of every membership.
  def organization_roles
    memberships.pluck(:organization_id, :role)
  end

  # A real account, never the staff's support actor.
  def support?
    false
  end

  # The user's current coach link, as a client (NUTRI-044). Not memoized:
  # it changes within a request when an invitation is accepted.
  def active_coach_link
    coach_links.active.includes(:coach, :organization).first
  end

  # True when a coach plans for this user and has not enabled the engine:
  # automatic plan generation is off for them.
  def coach_managed_plans?
    link = active_coach_link
    link.present? && !link.engine_plans
  end

  # Like Devise's send_reset_password_instructions, with the link to the web
  # backoffice instead of the app (NUTRI-103). Sent inline for the same reason
  # as below.
  def send_panel_reset_password_instructions
    token = set_reset_password_token
    PasswordResetMailer.with(user: self, token: token).panel_reset_link.deliver_now
  end

  protected

  # Devise hook: the reset email is our own (NUTRI-033), because Devise's links
  # to an HTML form that users don't have. Sent inline: an enqueued delivery
  # would write the raw token to Redis.
  def send_reset_password_instructions_notification(token)
    PasswordResetMailer.with(user: self, token: token).reset_link.deliver_now
  end
end
