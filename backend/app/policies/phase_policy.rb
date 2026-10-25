# frozen_string_literal: true

# Authorizes actions on an existing Phase record. index? is authorized
# against the parent Goal via GoalPolicy instead (same pattern as
# GoalsController), since #index lists phases scoped to a Goal, not a
# single Phase record.
class PhasePolicy < ApplicationPolicy
  def show?
    owner?
  end

  private

  def owner?
    record.goal.profile.user_id == user.id
  end
end
