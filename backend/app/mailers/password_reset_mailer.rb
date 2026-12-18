# frozen_string_literal: true

# Email with the link to set a new password (NUTRI-033). The link opens the
# athlete app's web build (APP_WEB_URL), which shares the route with the native
# app. Sent by User#send_reset_password_instructions.
class PasswordResetMailer < ApplicationMailer
  # Expo's web server, for development and test. Production sets APP_WEB_URL.
  DEFAULT_APP_WEB_URL = "http://localhost:8081"

  # params: user, token (raw)
  def reset_link
    @reset_url = "#{app_web_origin}/reset-password?#{{ token: params[:token] }.to_query}"
    @expiry_hours = User.reset_password_within.in_hours.to_i
    mail(to: params[:user].email, subject: t("password_reset.mailer.subject"))
  end

  private

  def app_web_origin
    ENV.fetch("APP_WEB_URL", "").strip.chomp("/").presence || DEFAULT_APP_WEB_URL
  end
end
