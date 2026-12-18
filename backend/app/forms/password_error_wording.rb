# frozen_string_literal: true

# «La contraseña» is feminine and Rails' generic messages are not. Reworded in
# the web forms only, so the API errors stay as they are.
module PasswordErrorWording
  REWORDED = %i[too_short too_long invalid].freeze

  private

  def password_error_message(error)
    return error.message unless REWORDED.include?(error.type)

    I18n.t("backoffice.auth.password_errors.#{error.type}", count: error.options[:count])
  end
end
