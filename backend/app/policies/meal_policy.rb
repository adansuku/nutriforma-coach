# frozen_string_literal: true

class MealPolicy < ApplicationPolicy
  def substitute?
    owner?
  end

  # PUT|DELETE /v1/meals/:id/completion
  def complete?
    owner?
  end

  private

  def owner?
    record.nutrition_plan.user_id == user.id
  end
end
