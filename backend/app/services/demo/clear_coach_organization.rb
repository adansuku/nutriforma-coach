# frozen_string_literal: true

module Demo
  # Removes the demo organization and the demo users with everything they
  # own. It only ever looks at the fixed demo emails and the demo
  # organization's name: any other user, organization or catalog row is left
  # alone. Safe to call when nothing exists.
  class ClearCoachOrganization
    def call
      ActiveRecord::Base.transaction do
        organization = Organization.find_by(name: Accounts.organization_name)
        destroy_users(client_users)
        destroy_organization(organization) if organization
        destroy_users(team_users)
      end
    end

    private

    def client_users
      User.where(email: Accounts::CLIENTS.map { |c| Accounts.client_email(c[:key]) })
    end

    def team_users
      User.where(email: Accounts::TEAM.keys.map { |role| Accounts.team_email(role) })
    end

    # Plans, check-ins, completions, notices, links and conversations go with
    # the user (dependent: :destroy / FK cascades).
    def destroy_users(scope)
      scope.find_each(&:destroy!)
    end

    # The own library and blocks are restricted on the organization: remove
    # the composition rows first, then blocks and items, then the rest.
    def destroy_organization(organization)
      BlockSlot.where(parent_block_id: organization.blocks.select(:id)).delete_all
      organization.blocks.find_each(&:destroy!)
      organization.recipes.find_each(&:destroy!)
      organization.exercises.find_each(&:destroy!)
      organization.reload.destroy!
    end
  end
end
