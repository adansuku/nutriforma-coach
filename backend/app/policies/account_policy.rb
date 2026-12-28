# frozen_string_literal: true

# «Mi cuenta» of the coach panel (NUTRI-103): everyone reads, edits and
# exports only their own account; `record` is the target User.
class AccountPolicy < ApplicationPolicy
  def show?
    record.id == user.id
  end

  def update?
    show?
  end

  def export?
    show?
  end
end
