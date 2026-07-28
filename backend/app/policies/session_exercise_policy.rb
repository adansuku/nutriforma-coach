# frozen_string_literal: true

class SessionExercisePolicy < ApplicationPolicy
  def substitute?
    record.session.training_plan.user_id == user.id
  end
end
