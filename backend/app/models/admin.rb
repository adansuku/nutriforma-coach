# frozen_string_literal: true

# Internal staff account (superadmin/operator) for the web admin panel.
# Separate from User (end users). Devise session auth + Avo wiring land in
# Phase 2 (admin). See docs/02-datos/esquema-bd.md → ADMIN.
class Admin < ApplicationRecord
  ROLES = %w[superadmin operator].freeze # future: trainer (MVP 4)

  validates :email, presence: true, uniqueness: true
  validates :role, inclusion: { in: ROLES }
end
