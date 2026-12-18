# frozen_string_literal: true

# ActionMailer delivery method that only logs the email (NUTRI-059). Used in
# production while no SMTP is configured, so nothing leaves the server.
class MailLogDelivery
  def initialize(_settings = {}); end

  def deliver!(mail)
    Rails.logger.info("[MailLogDelivery] to=#{Array(mail.to).join(',')} subject=#{mail.subject.inspect}")
  end
end
