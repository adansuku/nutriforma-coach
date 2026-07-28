# frozen_string_literal: true

class MeasurementPolicy < ApplicationPolicy
  # `create?` checks a real Measurement record; `index?` has no individual
  # record yet, so it checks the target User instead (see CheckinPolicy).
  def index?
    record.id == user.id
  end

  def create?
    record.user_id == user.id
  end
end
