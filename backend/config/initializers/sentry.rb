# frozen_string_literal: true

# Monitorización de errores. Solo se activa si SENTRY_DSN está definido,
# así que en desarrollo (sin DSN) no hace nada.
if ENV["SENTRY_DSN"].present?
  Sentry.init do |config|
    config.dsn = ENV["SENTRY_DSN"]
    config.breadcrumbs_logger = [ :active_support_logger, :http_logger ]
    config.environment = Rails.env
    # Muestreo de trazas de rendimiento (APM). Ajustar en producción.
    config.traces_sample_rate = ENV.fetch("SENTRY_TRACES_SAMPLE_RATE", "0.1").to_f
    config.send_default_pii = false
  end
end
