# frozen_string_literal: true

# GDPR account erasure (NUTRI-034). Requires the current password. Refused
# while the user is the last owner of an organization (they must hand it
# over first). Hard-deletes the user in one transaction; every dependent row
# goes with them through the `dependent:` options and FK actions (checked by
# spec/services/delete_account_spec.rb against every FK to users).
class DeleteAccount
  class Refused < StandardError; end

  def initialize(user:, password:)
    @user = user
    @password = password.to_s
  end

  # Raises Refused (message already localised) or returns true.
  def call
    raise Refused, I18n.t("users.errors.wrong_password") unless @user.valid_password?(@password)
    raise Refused, I18n.t("users.errors.last_owner") if last_owner?

    ActiveRecord::Base.transaction { @user.destroy! }
    true
  end

  private

  def last_owner?
    @user.memberships.includes(:organization).any?(&:last_owner?)
  end
end
