# frozen_string_literal: true

module Demo
  # Removes the demo organization and the demo users with everything they
  # own. It only ever looks at the fixed demo emails: the organization is the
  # one the demo owner owns (names are neither unique nor fixed, the panel can
  # rename it), so any other user, organization or catalog row is left alone.
  # Safe to call when nothing exists, and after the demo has been used.
  #
  # retired: also the accounts of clients the demo no longer has
  # (Accounts::RETIRED_CLIENTS). Only demo:clear asks for it: the rebuild
  # keeps them, with their own plans and without their link to the old
  # organization.
  class ClearCoachOrganization
    def initialize(retired: false)
      @retired = retired
    end

    def call
      ActiveRecord::Base.transaction do
        organizations = demo_organizations.to_a
        # The standalone athlete (NUTRI-030) may have joined the demo
        # organization while showing it; left there, their plans would block it.
        destroy_users(Accounts.client_emails + [ Accounts.athlete_email ])
        destroy_users(Accounts.retired_client_emails) if @retired
        organizations.each { |organization| destroy_organization(organization) }
        destroy_users(Accounts.team_emails)
      end
    end

    private

    def demo_organizations
      Organization.where(id: Membership.owners.joins(:user)
                                       .where(users: { email: Accounts.team_email(:owner) })
                                       .select(:organization_id))
    end

    # Plans, check-ins, completions, notices, links and conversations go with
    # the user (dependent: :destroy / FK cascades).
    def destroy_users(emails)
      User.where(email: emails).find_each(&:destroy!)
    end

    # The own library and blocks are restricted on the organization: remove
    # the composition rows first, then blocks and items (recipes before the
    # foods they are made of), then the rest.
    def destroy_organization(organization)
      refuse_when_planned_for_others!(organization)
      BlockSlot.where(parent_block_id: organization.blocks.select(:id)).delete_all
      organization.blocks.find_each(&:destroy!)
      organization.recipes.find_each(&:destroy!)
      organization.exercises.find_each(&:destroy!)
      organization.foods.find_each(&:destroy!)
      organization.reload.destroy!
    end

    # Someone who is not (or no longer) a demo account may have joined the demo organization
    # and have its library in their plans. Those plans are theirs: stop with
    # an explanation instead of deleting them (nothing has been removed).
    def refuse_when_planned_for_others!(organization)
      emails = planned_client_emails(organization)
      return if emails.empty?

      raise Error, I18n.t("demo.errors.library_in_use", locale: Accounts::LOCALE, emails: emails.join(", "))
    end

    def planned_client_emails(organization)
      trained = TrainingPlan.joins(sessions: :session_exercises)
                            .where(session_exercises: { exercise_id: organization.exercises.select(:id) })
      fed = NutritionPlan.joins(:meals).where(meals: { recipe_id: organization.recipes.select(:id) })
      User.where(id: trained.select(:user_id)).or(User.where(id: fed.select(:user_id))).order(:email).pluck(:email)
    end
  end
end
