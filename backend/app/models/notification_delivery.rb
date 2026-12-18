# frozen_string_literal: true

# A dedupe key already delivered by email/push without an in-app notice
# (NUTRI-059). Written only by Notify.
class NotificationDelivery < ApplicationRecord
  belongs_to :user

  # True the first time `dedupe_key` is claimed for `user`, false afterwards.
  # Safe inside a transaction and against concurrent calls.
  def self.claim(user, dedupe_key)
    transaction(requires_new: true) { create!(user: user, dedupe_key: dedupe_key) }
    true
  rescue ActiveRecord::RecordNotUnique
    false
  end
end
