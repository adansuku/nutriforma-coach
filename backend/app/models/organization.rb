# frozen_string_literal: true

# A coach's business (NUTRI-043). A solo coach is a one-person organization;
# a club or studio has several members. See
# docs/11-plataforma-entrenador/vision.md.
class Organization < ApplicationRecord
  has_many :memberships, dependent: :destroy
  has_many :users, through: :memberships
  has_many :invitations, dependent: :destroy
  has_many :coach_clients, dependent: :destroy
  has_many :calendar_operations, dependent: :delete_all
  # Staff support mode audit (NUTRI-075); the FK also cascades.
  has_many :support_events, dependent: :delete_all
  # AI generations and their usage (NUTRI-055); the FKs also cascade.
  has_many :ai_generations, dependent: :delete_all
  has_many :ai_usages, dependent: :delete_all
  # Private library (NUTRI-045). Never destroyed along with the organization:
  # items may be referenced by plans, so deleting an organization that still
  # owns library items is refused.
  has_many :exercises, dependent: :restrict_with_error
  has_many :recipes, dependent: :restrict_with_error
  has_many :foods, dependent: :restrict_with_error
  # Reusable blocks (NUTRI-046), refused the same way.
  has_many :blocks, dependent: :restrict_with_error
  # Image styles (NUTRI-057). Destroyed through Rails, not only by the FK
  # cascade, so their reference images and preview files are purged too
  # (after commit, so a refused deletion keeps them).
  has_many :image_styles, dependent: :destroy

  validates :name, presence: true, length: { maximum: 120 }
  # Monthly AI token quota override (NUTRI-055); nil → the default (Ai::Config).
  validates :ai_monthly_token_limit, numericality: { only_integer: true, greater_than_or_equal_to: 0 }, allow_nil: true

  # Monthly AI image budget override in USD (NUTRI-058); nil → Images::Config.
  validates :image_monthly_budget_usd, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true

  # Roles that can have clients (NUTRI-044).
  COACH_ROLES = %w[owner coach].freeze

  # The member behind `user_id` when their role is one of `roles`, else nil.
  # An id that isn't a uuid simply matches nobody.
  def member_user(user_id, roles:)
    memberships.includes(:user).find_by(user_id: user_id.to_s, role: roles)&.user
  end

  # Accent- and case-insensitive name search (backoffice).
  def self.search(term)
    where("unaccent(organizations.name) ILIKE unaccent(?)", "%#{sanitize_sql_like(term.to_s.strip)}%")
  end
end
