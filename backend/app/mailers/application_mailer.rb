class ApplicationMailer < ActionMailer::Base
  # MAILER_FROM sets the sender in production (NUTRI-059).
  default from: -> { ENV.fetch("MAILER_FROM", "Nutriforma <no-reply@nutriforma.app>") }
  layout "mailer"
end
