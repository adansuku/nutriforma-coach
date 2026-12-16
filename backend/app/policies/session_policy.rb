# frozen_string_literal: true

class SessionPolicy < ApplicationPolicy
  # PUT|DELETE /v1/sessions/:id/completion
  def complete?
    record.training_plan.user_id == user.id
  end
end
