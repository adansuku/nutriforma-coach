# frozen_string_literal: true

require Rails.root.join("lib/mail_log_delivery")

# `delivery_method = :log` writes the email to the log only (NUTRI-059).
ActiveSupport.on_load(:action_mailer) { add_delivery_method :log, MailLogDelivery }
