# frozen_string_literal: true

# GET /v1/coach (NUTRI-044): a user only sees their own coach and the
# client invitations addressed to them. `record` is the user.
class CoachPolicy < ApplicationPolicy
  def show?
    user.present? && record.id == user.id
  end
end
