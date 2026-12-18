# frozen_string_literal: true

# The same email for whoever signs in to the web backoffice (NUTRI-103): staff
# first, as in the sign-in, else a member of an organization. An athlete's
# account gets nothing: it recovers its password from the app.
class BackofficePasswordResetEmailJob < PasswordResetEmailJob
  private

  def account_for(email)
    admin = Admin.find_for_database_authentication(email: email)
    return admin if admin

    user = super
    user if user&.memberships&.exists?
  end

  def deliver_to(account)
    account.is_a?(Admin) ? super : account.send_panel_reset_password_instructions
  end
end
