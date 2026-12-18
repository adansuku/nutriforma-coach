# frozen_string_literal: true

# The owner renames the organization in «Ajustes» (NUTRI-103). Works on a copy
# and returns it: saved, or with its errors and the refused name. The
# organization passed in is never touched, so the menu keeps the saved name.
class RenameOrganization
  def initialize(organization, name)
    @organization = Organization.find(organization.id)
    @name = name.to_s
  end

  def call
    # PostgreSQL raises on null bytes.
    @organization.name = @name.delete("\0").strip
    @organization.valid?
    @organization.errors.add(:name, :invalid) if @name.include?("\0")
    @organization.save if @organization.errors.empty?
    @organization
  end
end
