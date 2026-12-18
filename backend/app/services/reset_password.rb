# frozen_string_literal: true

# Sets a new password with the emailed token (PUT /v1/auth/password, NUTRI-033)
# and signs the account out everywhere: rotating `jti` revokes every issued JWT,
# and the coach panel's cookie falls with the old password's salt.
#
# Raises ActiveRecord::RecordInvalid:
# - a missing, unknown, used or expired token → the same message for all;
# - an invalid password → its validation messages, and the token stays usable.
#   One with a null byte is invalid too: bcrypt raises ArgumentError on it.
class ResetPassword
  def initialize(token:, password:)
    @token = token
    @password = password
  end

  def call
    raise ActiveRecord::RecordInvalid, user_with_invalid_password if @password.to_s.include?("\0")

    ActiveRecord::Base.transaction do
      user = User.reset_password_by_token(reset_password_token: @token.to_s, password: @password.to_s)
      raise ActiveRecord::RecordInvalid, with_single_token_message(user) if user.errors.any?

      User.revoke_jwt(nil, user)
      user
    end
  end

  private

  def user_with_invalid_password
    User.new.tap { |user| user.errors.add(:password, :invalid) }
  end

  def with_single_token_message(user)
    if user.errors.include?(:reset_password_token)
      user.errors.clear
      user.errors.add(:base, :invalid_reset_token)
    end
    user
  end
end
