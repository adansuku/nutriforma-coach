# frozen_string_literal: true

module V1
  module Auth
    # Password recovery of the app's accounts (NUTRI-033). Public.
    # POST /v1/auth/password — asks for the email with the reset link
    # PUT /v1/auth/password — sets the new password with the emailed token
    #
    # Not a Devise controller: those redirect, need the session and reveal
    # whether the email has an account.
    class PasswordsController < ApplicationController
      # Longest address SMTP can deliver to (RFC 5321).
      EMAIL_MAX_LENGTH = 254

      # Provisional limit, per IP.
      rate_limit to: 10, within: 1.hour, only: :create, with: :render_too_many_requests

      # The same answer for every email. The account is only looked up in the
      # job, so neither the body nor the response time tells if it exists.
      def create
        email = user_params[:email].to_s.strip
        PasswordResetEmailJob.perform_later(email) if deliverable?(email)
        render json: { message: I18n.t("password_reset.requested") }, status: :accepted
      end

      def update
        ResetPassword.new(token: user_params[:reset_password_token], password: user_params[:password]).call
        head :no_content
      end

      private

      # A missing or non-object `user` counts as empty, never an error page.
      def user_params
        user = params[:user]
        user.is_a?(ActionController::Parameters) ? user.permit(:email, :reset_password_token, :password) : {}
      end

      # PostgreSQL rejects null bytes: the job would fail on every retry.
      def deliverable?(email)
        email.length <= EMAIL_MAX_LENGTH && email.match?(Devise.email_regexp) && email.exclude?("\0")
      end

      def render_too_many_requests
        render json: { error: I18n.t("password_reset.too_many_requests") }, status: :too_many_requests
      end
    end
  end
end
