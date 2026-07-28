# frozen_string_literal: true

# `user` here is the authenticated Admin (Backoffice::BaseController's
# pundit_user override), not an end-user User. `record` is the User whose
# subscription is being changed.
class AdminPolicy < ApplicationPolicy
  def subscription?
    user.superadmin?
  end
end
