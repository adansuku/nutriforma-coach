# frozen_string_literal: true

class TrainingPlanPolicy < ApplicationPolicy
  def index?
    record.id == user.id
  end

  def show?
    owner?
  end

  def generate?
    record.id == user.id
  end

  private

  def owner?
    record.user_id == user.id
  end
end
