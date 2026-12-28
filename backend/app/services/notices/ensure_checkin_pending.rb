# frozen_string_literal: true

module Notices
  # Lazily creates the "check-in pending" notice (NUTRI-029), no scheduler
  # needed. The week is the one CheckinsController#prepare offers. It is due
  # once a full week passed since the last check-in (or, with none yet, since
  # the profile was created). One per week (dedupe_key).
  class EnsureCheckinPending
    DUE_AFTER = 7.days

    def initialize(user, now: Time.current)
      @user = user
      @now = now
    end

    def call
      return unless @user.profile && due?

      week = (@user.checkins.maximum(:week) || 0) + 1
      Create.new(user: @user, kind: "checkin_pending", payload: { week: week },
                 dedupe_key: "checkin_pending:#{week}").call
    end

    private

    def due?
      since = @user.checkins.maximum(:created_at) || @user.profile.created_at
      since <= @now - DUE_AFTER
    end
  end
end
