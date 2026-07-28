# frozen_string_literal: true

class CheckinPolicy < ApplicationPolicy
  # `record` is the target `User` (their own checkins/prepare/creation) —
  # there's no individual Checkin instance to check before it's created, and
  # `index`/`prepare` operate on "my checkins" as a collection, not a record.
  def index?
    owner?
  end

  def create?
    owner?
  end

  private

  def owner?
    record.id == user.id
  end
end
