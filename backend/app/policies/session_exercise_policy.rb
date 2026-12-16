# frozen_string_literal: true

class SessionExercisePolicy < ApplicationPolicy
  def substitute?
    owner?
  end

  # PUT|DELETE /v1/session-exercises/:id/completion
  def complete?
    owner?
  end

  private

  def owner?
    record.session.training_plan.user_id == user.id
  end
end
