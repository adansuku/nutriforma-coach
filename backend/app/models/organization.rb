# frozen_string_literal: true

# A coach's business (NUTRI-043). A solo coach is a one-person organization;
# a club or studio has several members. See
# docs/11-plataforma-entrenador/vision.md.
class Organization < ApplicationRecord
  has_many :memberships, dependent: :destroy
  has_many :users, through: :memberships
  has_many :invitations, dependent: :destroy

  validates :name, presence: true, length: { maximum: 120 }

  # Accent- and case-insensitive name search (backoffice).
  def self.search(term)
    where("unaccent(organizations.name) ILIKE unaccent(?)", "%#{sanitize_sql_like(term.to_s.strip)}%")
  end
end
