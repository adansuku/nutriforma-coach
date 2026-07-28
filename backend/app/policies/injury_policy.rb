# frozen_string_literal: true

class InjuryPolicy < ApplicationPolicy
  def index?
    owner?
  end

  def create?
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
