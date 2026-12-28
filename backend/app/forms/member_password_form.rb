# frozen_string_literal: true

# New password of an organization member, from the emailed link (NUTRI-103), on
# top of ResetPassword. A refused password leaves the token usable.
class MemberPasswordForm
  include ActiveModel::Model
  include ActiveModel::Attributes
  include PasswordErrorWording

  attribute :token, :string
  attribute :password, :string
  attribute :password_confirmation, :string

  validate :confirmation_matches

  # Looks the token up without using it.
  def usable_token?
    return false if token.blank?

    User.with_reset_password_token(token)&.reset_password_period_valid? || false
  end

  # false with the errors on the form when nothing was changed.
  def save
    return false unless valid?

    ResetPassword.new(token: token, password: password).call
    true
  rescue ActiveRecord::RecordInvalid => e
    e.record.errors.each do |error|
      next errors.add(:password, password_error_message(error)) if error.attribute == :password

      errors.add(:base, error.full_message)
    end
    false
  end

  private

  def confirmation_matches
    errors.add(:password_confirmation, :confirmation) unless password.to_s == password_confirmation.to_s
  end
end
