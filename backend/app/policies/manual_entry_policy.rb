# frozen_string_literal: true

# Internal manual (NUTRI-040). `user` is the signed-in Admin: any staff member
# reads, writes and edits; only a superadmin deletes (provisional).
class ManualEntryPolicy < ApplicationPolicy
  def index?
    staff?
  end

  def show?
    staff?
  end

  def create?
    staff?
  end

  def update?
    staff?
  end

  # Pundit infers these from the form actions.
  def new?
    create?
  end

  def edit?
    update?
  end

  def destroy?
    staff? && user.superadmin?
  end

  class Scope < Scope
    def resolve
      user.is_a?(Admin) ? scope.all : scope.none
    end
  end

  private

  def staff?
    user.is_a?(Admin)
  end
end
