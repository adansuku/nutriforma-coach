# frozen_string_literal: true

# Emails the password reset link (NUTRI-033) to the account of the submitted
# email, if there is one. The token is created here and sent right away, so the
# raw value never reaches Redis. Active Job does not log the email address;
# Sidekiq does write it (never the token) when a run fails.
class PasswordResetEmailJob < ApplicationJob
  queue_as :default
  self.log_arguments = false
  # About ten minutes of retries: a reset link arriving days later is no use.
  sidekiq_options retry: 5

  # No second email while the last one is this recent.
  COOLDOWN = 1.minute

  def perform(email)
    account = account_for(email)
    return unless account

    # One transaction for the token and the delivery: when the delivery fails,
    # `reset_password_sent_at` rolls back and the cooldown does not swallow the
    # retry. The row lock makes simultaneous requests send a single email.
    account.with_lock do
      deliver_to(account) unless recently_sent?(account)
    end
  end

  private

  # BackofficePasswordResetEmailJob changes these two.
  def account_for(email)
    User.find_for_database_authentication(email: email)
  end

  def deliver_to(account)
    account.send_reset_password_instructions
  end

  def recently_sent?(account)
    account.reset_password_sent_at.present? && account.reset_password_sent_at > COOLDOWN.ago
  end
end
