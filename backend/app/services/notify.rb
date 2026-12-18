# frozen_string_literal: true

# The single emission point of notifications (NUTRI-059). Reads the user's
# preferences (NotificationPreference, defaults in NotificationCatalog) and
# delivers per channel:
#   in_app → Notices::Create (idempotent with a dedupe_key);
#   email  → NoticeMailer, enqueued with deliver_later;
#   push   → Notify::PushChannel, a hook until NUTRI-038.
# With a `dedupe_key` the email and push go out only the first time: a
# repeated call finds the notice already there and sends nothing.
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
    return notice if notice && !notice.previously_new_record?

    deliver_email if enabled?("email")
    Notify::PushChannel.deliver(@user, @kind, @payload) if enabled?("push")
    notice
  end

  private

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
