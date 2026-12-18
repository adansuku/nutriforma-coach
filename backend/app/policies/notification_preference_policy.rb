# frozen_string_literal: true

# Everyone reads and edits only their own preferences (NUTRI-059); `record`
# is the target User.
class NotificationPreferencePolicy < ApplicationPolicy
  def show?
    record.id == user.id
  end

  def update?
    show?
  end
end
