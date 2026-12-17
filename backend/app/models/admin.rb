# frozen_string_literal: true

# Internal staff account (superadmin/operator) for the web admin panel (Avo).
# Session-based devise auth (not JWT — that's for end users).
# See docs/02-datos/esquema-bd.md → ADMIN.
class Admin < ApplicationRecord
  devise :database_authenticatable, :recoverable, :rememberable, :validatable

  ROLES = %w[superadmin operator].freeze # future: trainer (MVP 4)

  # Support mode audit trail (NUTRI-075): an admin with events is kept.
  has_many :support_events, dependent: :restrict_with_error

  validates :role, inclusion: { in: ROLES }

  def superadmin?
    role == "superadmin"
  end
end
