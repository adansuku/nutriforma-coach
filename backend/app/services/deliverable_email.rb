# frozen_string_literal: true

# The email address submitted to ask for a reset link (NUTRI-033, NUTRI-103).
# Says whether it can receive mail, never whether it has an account.
module DeliverableEmail
  # Longest address SMTP can deliver to (RFC 5321).
  MAX_LENGTH = 254

  # The stripped address, or nil when nothing could be sent to it. PostgreSQL
  # rejects null bytes: the job would fail on every retry.
  def self.parse(value)
    email = value.to_s.strip
    email if email.length <= MAX_LENGTH && email.match?(Devise.email_regexp) && email.exclude?("\0")
  end
end
