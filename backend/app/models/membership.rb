# frozen_string_literal: true

# A user's role inside an organization (NUTRI-043). What each role may do
# lives in Organizations::PermissionMatrix, not here.
class Membership < ApplicationRecord
  ROLES = %w[owner coach assistant].freeze

  belongs_to :organization
  belongs_to :user

  validates :role, inclusion: { in: ROLES }
  validates :user_id, uniqueness: { scope: :organization_id }

  scope :owners, -> { where(role: "owner") }

  def owner?
    role == "owner"
  end

  # True when this is the only owner left: the organization must always
  # keep at least one.
  def last_owner?
    owner? && organization.memberships.owners.where.not(id: id).none?
  end
end
