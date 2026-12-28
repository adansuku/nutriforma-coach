# frozen_string_literal: true

# CORS para permitir que la app Expo (y la web) consuman la API.
# Orígenes permitidos por entorno vía CORS_ORIGINS (lista separada por comas).
# En desarrollo se permite todo por comodidad.
Rails.application.config.middleware.insert_before 0, Rack::Cors do
  allow do
    origins(
      if Rails.env.development?
        "*"
      else
        ENV.fetch("CORS_ORIGINS", "").split(",")
      end
    )

    resource "*",
      headers: :any,
      expose: [ "Authorization" ],
      methods: %i[get post put patch delete options head]
  end
end
