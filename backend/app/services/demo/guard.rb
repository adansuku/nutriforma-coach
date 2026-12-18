# frozen_string_literal: true

module Demo
  class Error < StandardError; end

  # Demo data never exists in production. Staging is a production-mode deploy
  # marked with APP_ENV=staging; development and test are always allowed.
  module Guard
    module_function

    def call!
      return unless Rails.env.production? && ENV["APP_ENV"] != "staging"

      raise Error, I18n.t("demo.errors.blocked_in_production", locale: Accounts::LOCALE)
    end
  end
end
