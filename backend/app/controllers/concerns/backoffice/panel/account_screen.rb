# frozen_string_literal: true

module Backoffice
  module Panel
    # The «Mi cuenta» page (NUTRI-103), rendered by its GET and, with 422, by
    # the two forms it holds. `account` is the user behind «Tus datos» and
    # `password_change` the one behind «Contraseña»: the refused copy of the
    # form that was sent, the signed-in user for the other.
    module AccountScreen
      extend ActiveSupport::Concern
      include PersonalScreen

      # Both forms tell whether the current password is right. Provisional
      # limit, per account and form.
      UPDATES_PER_HOUR = 20

      included do
        rate_limit to: UPDATES_PER_HOUR, within: 1.hour, only: :update,
                   by: -> { current_coach.id }, with: :too_many_updates
      end

      private

      def too_many_updates
        skip_authorization
        redirect_to backoffice_panel_account_path, status: :see_other,
                                                   alert: t("backoffice.panel.account.too_many_updates")
      end

      def render_account_screen(account: current_coach, password_change: current_coach, status: :ok)
        render "backoffice/panel/accounts/show", locals: { account: account, password_change: password_change },
                                                 status: status
      end

      def redirect_to_account(notice)
        redirect_to backoffice_panel_account_path, status: :see_other, notice: notice
      end
    end
  end
end
