Rails.application.routes.draw do
  # Health check para load balancer / uptime monitors (nativo de Rails 8):
  # 200 si la app arranca sin excepciones, 500 en caso contrario.
  get "up" => "rails/health#show", as: :rails_health_check

  # Devise auth (JWT). Mapping :user sin namespace para que warden-jwt lo
  # resuelva, pero con URLs bajo /v1/auth.
  devise_for :users,
    path: "v1/auth",
    path_names: { sign_in: "login", sign_out: "logout", registration: "register" },
    controllers: {
      sessions: "v1/auth/sessions",
      registrations: "v1/auth/registrations"
    }

  # Admin web (Avo): session auth for staff accounts, panel under /admin.
  devise_for :admins, path: "admin", skip: [ :registrations ]
  authenticate :admin do
    mount Avo::Engine, at: Avo.configuration.root_path
  end

  # API pública de la app (contrato en docs/03-api). Versionada bajo /v1.
  namespace :v1 do
    get "users/me", to: "users#me"

    # Perfil y formulario inicial
    resource :profile, only: %i[create show update], path: "profiles" do
      resources :injuries, only: %i[create index destroy]
    end
    get "profiles/me", to: "profiles#show"

    # Catálogos (solo lectura; el CRUD vive en el admin)
    resources :exercises, only: %i[index show]
    resources :recipes, only: %i[index show]
  end
end
