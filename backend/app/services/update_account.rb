# frozen_string_literal: true

# A member edits their name and email in «Mi cuenta» (NUTRI-103). Changing the
# email needs the current password: with only a borrowed session, a new email
# plus a password recovery would take the account over.
#
# Works on a copy of the user and returns it: saved, or with its errors and
# the refused values. The user passed in is never touched, so the page keeps
# showing the saved name around the form.
class UpdateAccount
  EMAIL_MAX_LENGTH = 254

  def initialize(user, name:, email:, current_password: nil)
    @account = User.find(user.id)
    @name = name.to_s
    @email = email.to_s
    @current_password = current_password.to_s
  end

  def call
    # PostgreSQL raises on null bytes, also in the uniqueness query.
    @account.assign_attributes(name: @name.delete("\0").strip, email: @email.delete("\0").strip.downcase)
    validate
    @account.save if @account.errors.empty?
    @account
  rescue ActiveRecord::RecordNotUnique
    @account.errors.add(:email, :taken)
    @account
  end

  private

  def validate
    @account.valid?
    @account.errors.add(:name, :blank) if @account.name.blank?
    @account.errors.add(:name, :invalid) if @name.include?("\0")
    @account.errors.add(:email, :invalid) if @email.include?("\0") || @account.email.length > EMAIL_MAX_LENGTH
    check_current_password if @account.email_changed?
  end

  def check_current_password
    return @account.errors.add(:current_password, :blank) if @current_password.blank?

    @account.errors.add(:current_password, :invalid) unless CurrentPassword.matches?(@account, @current_password)
  end
end
