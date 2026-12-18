# frozen_string_literal: true

class Notify
  # Push hook (NUTRI-059). Real delivery arrives with NUTRI-038; until then
  # push preferences are stored and a delivery is only logged.
  module PushChannel
    def self.deliver(user, kind, _payload)
      Rails.logger.info("[Notify::PushChannel] push pending (NUTRI-038) user=#{user.id} kind=#{kind}")
    end
  end
end
