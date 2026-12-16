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

  # Coach platform (NUTRI-043): organizations the user belongs to, and the
  # member invitations they sent or accepted.
  has_many :memberships, dependent: :destroy
  has_many :organizations, through: :memberships
  has_many :sent_invitations, class_name: "Invitation", foreign_key: :invited_by_id,
                              inverse_of: :invited_by, dependent: :destroy
  has_many :accepted_invitations, class_name: "Invitation", foreign_key: :accepted_by_id,
                                  inverse_of: :accepted_by, dependent: :nullify

  SUBSCRIPTIONS = %w[free pro elite].freeze
  validates :subscription, inclusion: { in: SUBSCRIPTIONS }

  # `coach` marks a professional account (registered as a coach or joined an
  # organization through an invitation). Both values are self-assignable at
  # registration; organization roles live in Membership.
  ROLES = %w[athlete coach].freeze
  validates :role, inclusion: { in: ROLES }

  def coach?
    role == "coach"
  end
end
