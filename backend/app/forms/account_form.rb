# frozen_string_literal: true

# Public web registration (NUTRI-100) on top of RegisterUser. Collects the
# model errors under the form's own attribute names, so the messages read
# well on screen without changing the wording of the API errors.
class AccountForm
  include ActiveModel::Model
  include ActiveModel::Attributes

  attribute :name, :string
  attribute :email, :string
  attribute :password, :string

  validates :name, presence: true

  # Returns the new User, or nil with the errors on the form (nothing is
  # created then). `extra` is set by the server only (role, token).
  def register(**extra)
    return unless valid?

    RegisterUser.new(attributes.symbolize_keys.merge(extra)).call
  rescue ActiveRecord::RecordInvalid => e
    absorb(e.record)
    nil
  end

  private

  def absorb(record)
    record.errors.each do |error|
      attribute = form_attribute(record, error.attribute)
      if attribute
        errors.add(attribute, message_for(attribute, error))
      else
        errors.add(:base, error.full_message)
      end
    end
  end

  # «La contraseña» is feminine and the generic length messages are not. Only
  # reworded here, so the API errors stay as they are.
  def message_for(attribute, error)
    return error.message unless attribute == :password && %i[too_short too_long].include?(error.type)

    I18n.t("backoffice.auth.password_errors.#{error.type}", count: error.options[:count])
  end

  def form_attribute(record, attribute)
    attribute = :"organization_#{attribute}" if record.is_a?(Organization)
    attribute if self.class.attribute_names.include?(attribute.to_s)
  end
end
