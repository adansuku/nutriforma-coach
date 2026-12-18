# frozen_string_literal: true

module Backoffice
  module Panel
    # The «Contraseña» form of «Mi cuenta» (NUTRI-103):
    #   PATCH /admin/panel/account/password
    #         account_password[current_password, password, password_confirmation]
    # Every other web session and every JWT falls; this browser stays signed in
    # with a renewed session and the same active organization.
    class AccountPasswordsController < BaseController
      include Backoffice::CoachSignIn
      include AccountScreen

      def update
        authorize current_coach, policy_class: AccountPolicy
        user = ChangePassword.new(current_coach, **password_params).call
        return render_account_screen(password_change: user, status: :unprocessable_content) if user.errors.any?

        renew_session(user)
        redirect_to_account(t("backoffice.panel.account.password.saved"))
      end

      private

      def renew_session(user)
        organization_id = current_organization.id
        start_coach_session(user)
        session[SESSION_ORGANIZATION_KEY] = organization_id
      end

      def password_params
        submitted = params.expect(account_password: %i[current_password password password_confirmation])
        { current_password: submitted[:current_password], password: submitted[:password],
          password_confirmation: submitted[:password_confirmation] }
      end
    end
  end
end
