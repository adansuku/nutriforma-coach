# frozen_string_literal: true

# Creates an organization with `owner` as its first (owner) member
# (NUTRI-043). Used when a coach registers: a solo coach is a one-person
# organization. The name defaults to an i18n "Organization of <name>".
class CreateOrganization
  MAX_NAME_LENGTH = 120

  def initialize(owner:, name: nil)
    @owner = owner
    @name = name.to_s.strip
  end

  def call
    ActiveRecord::Base.transaction do
      organization = Organization.create!(name: @name.presence || default_name)
      organization.memberships.create!(user: @owner, role: "owner")
      organization
    end
  end

  private

  def default_name
    I18n.t("organizations.default_name", name: @owner.name.presence || @owner.email)
        .truncate(MAX_NAME_LENGTH)
  end
end
