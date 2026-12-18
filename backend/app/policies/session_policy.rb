# frozen_string_literal: true

class SessionPolicy < ApplicationPolicy
  # PUT|DELETE /v1/sessions/:id/completion
  def complete?
    owner?
  end

  # PUT|DELETE /v1/sessions/:id/feedback
  def feedback?
    owner?
  end

  private

  def owner?
    record.training_plan.user_id == user.id
  end
end
