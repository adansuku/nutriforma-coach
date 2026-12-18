# frozen_string_literal: true

# The single emission point of notifications (NUTRI-059). Reads the user's
# preferences (NotificationPreference, defaults in NotificationCatalog) and
# delivers per channel:
#   in_app → Notices::Create (idempotent with a dedupe_key);
#   email  → NoticeMailer, enqueued with deliver_later;
#   push   → Notify::PushChannel, a hook until NUTRI-038.
# With a `dedupe_key` the email and push go out only the first time: a
# repeated call finds the notice already there (or, with in-app off, the
# NotificationDelivery row) and sends nothing.
# → the Notice, or nil when in-app is off (or the call was ignored).
class Notify
  def self.call(user:, kind:, payload: {}, dedupe_key: nil)
    new(user: user, kind: kind, payload: payload, dedupe_key: dedupe_key).call
  end

  def initialize(user:, kind:, payload: {}, dedupe_key: nil)
    @user = user
    @kind = kind.to_s
    @payload = (payload || {}).deep_stringify_keys
    @dedupe_key = dedupe_key
  end

  def call
    return unless @user && NotificationCatalog::NOTICE_KINDS.include?(@kind)

    notice = create_notice if enabled?("in_app")
    email = enabled?("email")
    push = enabled?("push")
    return notice unless (email || push) && first_delivery?(notice)

    deliver_email if email
    Notify::PushChannel.deliver(@user, @kind, @payload) if push
    notice
  end

  private

  # Whether this dedupe key has not gone out by email/push yet. With in-app
  # on, a notice that already existed means it has; with in-app off there is
  # no notice, so a NotificationDelivery row remembers the key.
  def first_delivery?(notice)
    return true unless @dedupe_key
    return notice.previously_new_record? && !delivered_without_notice? if notice

    !@user.notices.exists?(dedupe_key: @dedupe_key) && NotificationDelivery.claim(@user, @dedupe_key)
  end

  def delivered_without_notice?
    NotificationDelivery.exists?(user_id: @user.id, dedupe_key: @dedupe_key)
  end

  def enabled?(channel)
    NotificationPreference.enabled?(@user, @kind, channel)
  end

  def create_notice
    Notices::Create.new(user: @user, kind: @kind, payload: @payload, dedupe_key: @dedupe_key).call
  end

  def deliver_email
    NoticeMailer.with(user: @user, kind: @kind, payload: @payload).notice.deliver_later
  end
end
