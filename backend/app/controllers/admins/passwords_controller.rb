# frozen_string_literal: true

module Admins
  # Password recovery of the whole /admin site (NUTRI-103). Asking for the link
  # serves staff and organization members and never tells them apart, nor says
  # whether the email has an account: the lookup runs in a job. Setting the new
  # password with the link is Devise's flow for staff and
  # Admins::MemberPasswordsController for members.
  class PasswordsController < Devise::PasswordsController
    # Provisional limit, per IP (same as the API's).
    rate_limit to: 10, within: 1.hour, only: :create, with: :render_too_many_requests

    def create
      email = DeliverableEmail.parse(submitted_email)
      BackofficePasswordResetEmailJob.perform_later(email) if email
      redirect_to new_admin_session_path, status: :see_other, notice: t("password_reset.panel_requested")
    end

    private

    def submitted_email
      lenient_params(:admin, :email)[:email]
    end

    def render_too_many_requests
      self.resource = resource_class.new(email: submitted_email)
      flash.now[:alert] = t("password_reset.too_many_requests")
      render :new, status: :too_many_requests
    end
  end
end
