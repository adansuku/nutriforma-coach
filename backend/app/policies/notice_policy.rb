# frozen_string_literal: true

# An athlete sees and reads only their own notices. `index?`/`read_all?` check
# the target User (a collection); `read?` a Notice. Others' notices are out of
# the scope, so they answer 404.
class NoticePolicy < ApplicationPolicy
  def index?
    record.id == user.id
  end

  def read_all?
    index?
  end

  def read?
    record.user_id == user.id
  end

  class Scope < Scope
    def resolve
      scope.where(user_id: user.id)
    end
  end
end
