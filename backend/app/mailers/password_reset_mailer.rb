# frozen_string_literal: true

# Email with the link to set a new password. The app's accounts (NUTRI-033) get
# a link to the athlete app's web build (APP_WEB_URL), which shares the route
# with the native app; organization members who ask from /admin (NUTRI-103), a
# link to the backoffice. Sent by User, inline.
class PasswordResetMailer < ApplicationMailer
  # Expo's web server, for development and test. Production sets APP_WEB_URL.
  DEFAULT_APP_WEB_URL = "http://localhost:8081"

  # params: user, token (raw)
  def reset_link
    deliver_link("#{app_web_origin}/reset-password?#{{ token: params[:token] }.to_query}")
  end

  # params: user, token (raw)
  def panel_reset_link
    deliver_link(member_reset_password_url(token: params[:token]))
  end

  private

  def deliver_link(url)
    @reset_url = url
    @expiry_hours = User.reset_password_within.in_hours.to_i
    mail(to: params[:user].email, subject: t("password_reset.mailer.subject"), template_name: "reset_link")
  end

  def app_web_origin
    ENV.fetch("APP_WEB_URL", "").strip.chomp("/").presence || DEFAULT_APP_WEB_URL
  end
end
