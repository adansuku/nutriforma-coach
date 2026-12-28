# frozen_string_literal: true

class SubstitutionPolicy < ApplicationPolicy
  def index?
    record.id == user.id
  end
end
