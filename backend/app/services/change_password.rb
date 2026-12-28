# frozen_string_literal: true

# A signed-in member changes their password in «Mi cuenta» (NUTRI-103).
# Rotating `jti` revokes every issued JWT and the new password's salt closes
# every web session; the caller signs the current one in again.
#
# Works on a copy of the user and returns it: saved, or with its errors.
class ChangePassword
  def initialize(user, current_password:, password:, password_confirmation:)
    @account = User.find(user.id)
    @current_password = current_password.to_s
    @password = password.to_s
    @password_confirmation = password_confirmation.to_s
  end

  def call
    validate
    return @account if @account.errors.any?

    User.transaction do
      @account.save!
      User.revoke_jwt(nil, @account)
    end
    @account
  end

  private

  def validate
    current_password_error = find_current_password_error
    if @password.include?("\0") # bcrypt raises ArgumentError on it
      @account.errors.add(:password, :invalid)
    else
      @account.assign_attributes(password: @password, password_confirmation: @password_confirmation)
      @account.valid?
    end
    @account.errors.add(:current_password, current_password_error) if current_password_error
  end

  # Checked before the new password replaces the stored one in the copy.
  def find_current_password_error
    return :blank if @current_password.blank?

    :invalid unless CurrentPassword.matches?(@account, @current_password)
  end
end
