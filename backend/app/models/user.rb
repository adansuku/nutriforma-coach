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

  SUBSCRIPTIONS = %w[free pro elite].freeze
  validates :subscription, inclusion: { in: SUBSCRIPTIONS }
end
