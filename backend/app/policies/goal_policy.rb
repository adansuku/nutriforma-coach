# frozen_string_literal: true

# Authorizes actions on an existing Goal record — including PhasesController
# actions, which authorize against the parent Goal (record here) the same
# way InjuriesController authorizes against the parent Profile.
# GoalsController#index/#create authorize against the Profile itself via
# ProfilePolicy instead, since there's no Goal record yet at that point.
class GoalPolicy < ApplicationPolicy
  def show?
    owner?
  end

  def update?
    owner?
  end

  def destroy?
    owner?
  end

  private

  def owner?
    record.profile.user_id == user.id
  end
end
