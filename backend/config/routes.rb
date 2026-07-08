Rails.application.routes.draw do
  # Health check para load balancer / uptime monitors (nativo de Rails 8):
  # 200 si la app arranca sin excepciones, 500 en caso contrario.
  get "up" => "rails/health#show", as: :rails_health_check

  # API pública de la app (contrato en docs/03-api). Versionada bajo /v1.
  namespace :v1 do
    # Los endpoints se añaden por fase (auth, perfil, catálogos, planes…).
  end
end
