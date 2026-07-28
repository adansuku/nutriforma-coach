# frozen_string_literal: true

class ProfilePolicy < ApplicationPolicy
  def show?
    owner?
  end

  def create?
    owner?
  end

  def update?
    owner?
  end

  private

  def owner?
    record.user_id == user.id
  end
end
