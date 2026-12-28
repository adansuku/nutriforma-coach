# frozen_string_literal: true

module Backoffice
  module Panel
    # «Mi cuenta» of an organization member (NUTRI-103):
    #   GET   /admin/panel/account
    #   PATCH /admin/panel/account          account[name, email, current_password]
    #   GET   /admin/panel/account/export   everything stored about them (JSON)
    # The password has its own controller (AccountPasswordsController).
    class AccountsController < BaseController
      include AccountScreen

      def show
        authorize current_coach, policy_class: AccountPolicy
        render_account_screen
      end

      def update
        authorize current_coach, policy_class: AccountPolicy
        account = UpdateAccount.new(current_coach, **account_params).call
        return render_account_screen(account: account, status: :unprocessable_content) if account.errors.any?

        redirect_to_account(t("backoffice.panel.account.details.saved"))
      end

      def export
        authorize current_coach, policy_class: AccountPolicy
        no_store
        send_data JSON.pretty_generate(ExportUserData.new(current_coach).call.as_json),
                  type: "application/json", disposition: "attachment",
                  filename: t("backoffice.panel.account.privacy.export_filename", date: Date.current.iso8601)
      end

      private

      def account_params
        submitted = params.expect(account: %i[name email current_password])
        { name: submitted[:name], email: submitted[:email], current_password: submitted[:current_password] }
      end
    end
  end
end
