# frozen_string_literal: true

# Public web registration (NUTRI-100) on top of RegisterUser. Collects the
# model errors under the form's own attribute names, so the messages read
# well on screen without changing the wording of the API errors.
class AccountForm
  include ActiveModel::Model
  include ActiveModel::Attributes
  include PasswordErrorWording

  attribute :name, :string
  attribute :email, :string
  attribute :password, :string
  # Acceptance of the privacy policy (GDPR, NUTRI-103). Saved as `consented_at`.
  attribute :consent, :boolean, default: false

  validates :name, presence: true
  # Rails lets a nil acceptance through by default.
  validates :consent, acceptance: { allow_nil: false }
  validate :no_null_bytes

  # Returns the new User, or nil with the errors on the form (nothing is
  # created then). `extra` is set by the server only (role, token).
  def register(**extra)
    return unless valid?

    account = attributes.symbolize_keys.except(:consent)
    RegisterUser.new(account.merge(consented_at: Time.current, **extra)).call
  rescue ActiveRecord::RecordInvalid => e
    absorb(e.record)
    nil
  end

  private

  # bcrypt and PostgreSQL raise on them.
  def no_null_bytes
    attributes.each do |name, value|
      next unless value.is_a?(String) && value.include?("\0")

      name == "password" ? errors.add(:password, I18n.t("backoffice.auth.password_errors.invalid")) : errors.add(name, :invalid)
    end
  end

  def absorb(record)
    record.errors.each do |error|
      attribute = form_attribute(record, error.attribute)
      if attribute
        errors.add(attribute, attribute == :password ? password_error_message(error) : error.message)
      else
        errors.add(:base, error.full_message)
      end
    end
  end

  def form_attribute(record, attribute)
    attribute = :"organization_#{attribute}" if record.is_a?(Organization)
    attribute if self.class.attribute_names.include?(attribute.to_s)
  end
end
