# frozen_string_literal: true

class AdjustmentPolicy < ApplicationPolicy
  def index?
    record.id == user.id
  end
end
