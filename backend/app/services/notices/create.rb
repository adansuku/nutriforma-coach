# frozen_string_literal: true

module Notices
  # The single origin of in-app notices (NUTRI-029); a future push (NUTRI-038)
  # reuses it. With a `dedupe_key` it is idempotent per user: a second call
  # returns the existing notice. Safe inside a transaction.
  class Create
    def initialize(user:, kind:, payload: {}, dedupe_key: nil)
      @user = user
      @kind = kind.to_s
      @payload = payload
      @dedupe_key = dedupe_key
    end

    def call
      existing = find_existing
      return existing if existing

      # Savepoint: a unique violation must not abort an outer transaction.
      Notice.transaction(requires_new: true) do
        @user.notices.create!(kind: @kind, payload: @payload, dedupe_key: @dedupe_key)
      end
    rescue ActiveRecord::RecordNotUnique
      find_existing
    end

    private

    def find_existing
      @dedupe_key && @user.notices.find_by(dedupe_key: @dedupe_key)
    end
  end
end
