# frozen_string_literal: true

class MealPolicy < ApplicationPolicy
  def substitute?
    record.nutrition_plan.user_id == user.id
  end
end
