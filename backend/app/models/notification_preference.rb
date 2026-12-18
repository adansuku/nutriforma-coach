# frozen_string_literal: true

# A user's choice for one kind on one channel (NUTRI-059). Only changed values
# are stored; the rest is NotificationCatalog.default. Read it through
# `NotificationPreference.enabled?` or `.resolve`.
class NotificationPreference < ApplicationRecord
  belongs_to :user

  validates :kind, inclusion: { in: NotificationCatalog::ALL_KINDS }
  validates :channel, inclusion: { in: NotificationCatalog::CHANNELS }
  validates :enabled, inclusion: { in: [ true, false ] }
  validates :kind, uniqueness: { scope: %i[user_id channel] }

  def self.enabled?(user, kind, channel)
    stored = where(user_id: user.id, kind: kind.to_s, channel: channel.to_s).pick(:enabled)
    stored.nil? ? NotificationCatalog.default(kind, channel) : stored
  end

  # { kind => { channel => bool } } for `kinds`, defaults resolved.
  def self.resolve(user, kinds)
    stored = where(user_id: user.id, kind: kinds).pluck(:kind, :channel, :enabled)
                                               .to_h { |kind, channel, enabled| [ [ kind, channel ], enabled ] }
    kinds.index_with do |kind|
      NotificationCatalog::CHANNELS.index_with do |channel|
        stored.fetch([ kind, channel ]) { NotificationCatalog.default(kind, channel) }
      end
    end
  end
end
