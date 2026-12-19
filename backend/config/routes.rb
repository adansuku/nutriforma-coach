Rails.application.routes.draw do
  # Health check para load balancer / uptime monitors (nativo de Rails 8):
  # 200 si la app arranca sin excepciones, 500 en caso contrario.
  get "up" => "rails/health#show", as: :rails_health_check

  # Root: the admin dashboard if signed in, otherwise the admin login.
  root to: "root#index"

  # Devise auth (JWT). Mapping :user sin namespace para que warden-jwt lo
  # resuelva, pero con URLs bajo /v1/auth.
  devise_for :users,
    path: "v1/auth",
    path_names: { sign_in: "login", sign_out: "logout", registration: "register" },
    skip: [ :passwords ], # HTML forms of Devise; the API has its own (NUTRI-033)
    controllers: {
      sessions: "v1/auth/sessions",
      registrations: "v1/auth/registrations"
    }

  # Custom admin panel, under /admin. One login for staff (Admin) and
  # organization members (coach panel, NUTRI-073): see Admins::SessionsController.
  devise_for :admins, path: "admin", skip: [ :registrations ],
    controllers: { sessions: "admins/sessions", passwords: "admins/passwords" }
  # Public web onboarding of professionals (NUTRI-100): coach sign-up and
  # acceptance of a member invitation. Cookie session (scope :coach), no JWT.
  scope "admin", module: "admins" do
    get "sign_up", to: "coach_sign_ups#new", as: :coach_sign_up
    post "sign_up", to: "coach_sign_ups#create"
    # New password of an organization member, from the emailed link (NUTRI-103)
    get "reset_password", to: "member_passwords#edit", as: :member_reset_password
    put "reset_password", to: "member_passwords#update"
    scope "invitations/:token", controller: "member_invitations" do
      get "/", action: :show, as: :member_invitation
      post "register", action: :register, as: :register_member_invitation
      post "sign_in", action: :login, as: :login_member_invitation
      post "accept", action: :accept, as: :accept_member_invitation
      delete "session", action: :switch_account, as: :member_invitation_session
    end
  end

  # URL stays /admin; the controller namespace is Backoffice to avoid clashing
  # with the Admin model. Auth is enforced in Backoffice::BaseController
  # (authenticate_admin!), so no route-level `authenticate` wrapper needed.
  namespace :backoffice, path: "admin" do
    root to: "dashboard#index", as: :dashboard
    resources :recipes, only: %i[index new create edit update destroy]
    resources :foods, only: %i[index new create edit update destroy]
    resources :exercises, only: %i[index new create edit update destroy]
    resources :users, only: %i[index show] do
      patch :subscription, on: :member
    end
    resources :organizations, only: %i[index show] do
      # Staff opens the organization's coach panel in support mode (NUTRI-075)
      post :support, on: :member, to: "support_sessions#create"
    end
    # AI review (NUTRI-055): global generations launched by staff and the
    # queue of global AI drafts with quick publish / discard.
    get "ai_review", to: "ai_review#index"
    post "ai_review/generations", to: "ai_review#generate", as: :ai_review_generations
    get "ai_review/generations/:id", to: "ai_review#generation", as: :ai_review_generation
    patch "ai_review/:kind/:id/publish", to: "ai_review#publish", as: :publish_ai_review_item,
                                         constraints: { kind: /recipes|exercises/ }
    delete "ai_review/:kind/:id", to: "ai_review#destroy", as: :ai_review_item,
                                  constraints: { kind: /recipes|exercises/ }
    get "search", to: "search#index"
    # Internal team manual (NUTRI-040). Explicit `only`: api_only skips new/edit.
    resources :manual_entries, path: "manual", only: %i[index show new create edit update destroy]
    # Global image styles (NUTRI-057) and their previews on a catalog item;
    # each preview card polls `previews#show` while it runs.
    resources :image_styles, only: %i[index new create edit update destroy] do
      resources :previews, only: %i[create show], controller: "image_style_previews"
    end
    # AI images of the global exercises and recipes (NUTRI-058): drafts to
    # review, generation per item and the batch action of the catalog lists.
    get "item_images", to: "item_images#index", as: :item_images
    get "item_images/progress", to: "item_images#progress", as: :progress_item_images
    post "item_images/approve_all", to: "item_images#approve_all", as: :approve_all_item_images
    get "item_images/:id", to: "item_images#show", as: :item_image
    post "item_images/:id/approve", to: "item_images#approve", as: :approve_item_image
    post "item_images/:id/discard", to: "item_images#discard", as: :discard_item_image
    post ":kind/:item_id/images", to: "item_images#create", as: :create_item_image,
                                  constraints: { kind: /exercises|recipes/ }
    get ":kind/images/batch/new", to: "item_image_batches#new", as: :new_item_image_batch,
                                  constraints: { kind: /exercises|recipes/ }
    post ":kind/images/batch", to: "item_image_batches#create", as: :item_image_batch,
                               constraints: { kind: /exercises|recipes/ }
  end

  # Coach panel inside the backoffice (NUTRI-073): organization members signed
  # in through the Warden scope :coach. Auth in Backoffice::Panel::BaseController.
  namespace :panel, path: "admin/panel", module: "backoffice/panel", as: "backoffice_panel" do
    root to: "dashboard#show"
    resources :clients, only: %i[index show new create] do
      post :archive, on: :member
      # «Equipo» of the client's file (NUTRI-101): change the coach (owner)
      # and add / remove assistants (:id is the assistant's user id).
      resource :coach, only: :update, controller: "client_coaches"
      # The client's conversation (NUTRI-060); ?session_id= / ?meal_id= open it
      # with that card as the anchor of the message being written.
      resource :conversation, only: %i[show create]
      resources :assistants, only: %i[create destroy], controller: "client_assistants"
      # The client's plan as a PDF (NUTRI-039): dialog, status card and file
      resources :plan_exports, only: %i[new create show] do
        get :download, on: :member
      end
      # The client's calendar (NUTRI-053): week / month view and its
      # operations over Calendar::* (apply / copy / engine draft go through a
      # dry-run preview in a dialog before `confirm`).
      resource :calendar, only: :show, controller: "client_calendars" do
        get "apply/new", to: "calendar_applies#new", as: :new_apply
        post :apply, to: "calendar_applies#create"
        get "copy/new", to: "calendar_copies#new", as: :new_copy
        post :copy, to: "calendar_copies#create"
        post :engine_draft, to: "calendar_engine_drafts#create"
        post :move, to: "calendar_moves#create"
        post :undo, to: "calendar_operations#undo"
        # Saved blocks of the side panel (search / kind → Turbo Frame)
        get :blocks, to: "calendar_blocks#index"
        resources :operations, only: :index, controller: "calendar_operations" do
          post :reapply, on: :member
        end
        # Point edits (not undoable): the session's page, the meal's dialog,
        # and «Guardar como bloque» of a session or of a day's meals.
        resources :sessions, only: %i[edit update destroy], controller: "calendar_sessions" do
          post :save_as_block, on: :member
        end
        resources :meals, only: %i[edit update destroy], controller: "calendar_meals"
        get "days/:date/save_as_block/new", to: "calendar_days#new", as: :new_day_block
        post "days/:date/save_as_block", to: "calendar_days#create", as: :day_block
      end
    end
    # «Calendario» in the nav: pick a client to open their calendar
    get "calendar", to: "calendars#index", as: :calendar
    get "settings", to: "settings#show", as: :settings
    patch "settings", to: "settings#update" # rename the organization (NUTRI-103)
    # The organization's image styles (NUTRI-057, owner only) and their
    # previews on a library item; each preview card polls `previews#show`.
    resources :image_styles, path: "settings/image_styles", only: %i[index new create edit update destroy] do
      resources :previews, only: %i[create show], controller: "image_style_previews"
    end
    # Check-in inbox and the coach's decision on each one (NUTRI-061)
    resources :checkins, only: %i[index show update]
    # Message inbox (NUTRI-060); each thread is the client's conversation
    get "messages", to: "messages#index", as: :messages
    resources :memberships, only: %i[update destroy]
    resources :invitations, only: %i[create destroy]
    # The coach's notices and notification preferences (NUTRI-059)
    resources :notices, only: :index do
      post :read_all, on: :collection
    end
    resource :notification_preferences, only: %i[show update]
    # «Mi cuenta»: the member's own data, password and export (NUTRI-103)
    resource :account, only: %i[show update] do
      resource :password, only: :update, controller: "account_passwords"
      get :export
    end
    # Switch the active organization (users with several memberships)
    resource :organization, only: :update
    # Staff leaves support mode (NUTRI-075)
    resource :support, only: :destroy, controller: "support_sessions"
    # Library (NUTRI-051): the organization's exercises plus the global catalog
    get "library", to: redirect("/admin/panel/library/exercises"), as: :library
    # Explicit `only`: in api_only apps `resources` skips new/edit by default.
    resources :library_exercises, path: "library/exercises", only: %i[index new create edit update destroy] do
      member do
        post :duplicate
        put :favorite
        delete :favorite, action: :unfavorite
      end
    end
    # Recipe library (NUTRI-052) and the food picker of its ingredients form
    get "library/recipes/picker/foods", to: "recipe_food_pickers#foods", as: :recipe_picker_foods
    resources :library_recipes, path: "library/recipes", only: %i[index new create edit update destroy] do
      member do
        post :duplicate
        put :favorite
        delete :favorite, action: :unfavorite
      end
    end
    # Block templates of Nutriforma (NUTRI-114): read-only previews and «Duplicar en mis bloques»
    resources :library_templates, path: "library/templates", only: %i[index show] do
      post :duplicate, on: :member
    end
    # Training (NUTRI-051) and nutrition (NUTRI-052) blocks and their editors
    get "blocks/picker/exercises", to: "block_pickers#exercises", as: :block_picker_exercises
    get "blocks/picker/recipes", to: "block_pickers#recipes", as: :block_picker_recipes
    get "blocks/picker/blocks", to: "block_pickers#blocks", as: :block_picker_blocks
    # Live totals of a nutrition editor (computed on the server, Turbo Stream)
    post "blocks/nutrition_preview", to: "blocks#nutrition_preview", as: :block_nutrition_preview
    resources :blocks, only: %i[index new create edit update destroy] do
      member do
        post :duplicate
        post :scale
      end
    end
    # AI images of library items (NUTRI-058): the drafts screen, the card each
    # generation polls, approve/discard, generation per item and the batch
    # action of the library lists.
    get "library/images", to: "item_images#index", as: :item_images
    get "library/images/progress", to: "item_images#progress", as: :progress_item_images
    post "library/images/approve_all", to: "item_images#approve_all", as: :approve_all_item_images
    get "library/images/:id", to: "item_images#show", as: :item_image
    post "library/images/:id/approve", to: "item_images#approve", as: :approve_item_image
    post "library/images/:id/discard", to: "item_images#discard", as: :discard_item_image
    post "library/:kind/:item_id/images", to: "item_images#create", as: :create_item_image,
                                          constraints: { kind: /exercises|recipes/ }
    get "library/:kind/images/batch/new", to: "item_image_batches#new", as: :new_item_image_batch,
                                          constraints: { kind: /exercises|recipes/ }
    post "library/:kind/images/batch", to: "item_image_batches#create", as: :item_image_batch,
                                       constraints: { kind: /exercises|recipes/ }
    # AI generation of library drafts (NUTRI-055); each card polls `show`
    resources :ai_generations, path: "ai", only: %i[index create show]
  end

  # API pública de la app (contrato en docs/03-api). Versionada bajo /v1.
  namespace :v1 do
    # Password recovery (NUTRI-033)
    post "auth/password", to: "auth/passwords#create"
    put "auth/password", to: "auth/passwords#update"

    get "users/me", to: "users#me"
    put "users/me/disclaimer", to: "users#disclaimer"
    get "users/me/export", to: "users#export"
    delete "users/me", to: "users#destroy"

    # Perfil y formulario inicial
    resource :profile, only: %i[create show update], path: "profiles" do
      resources :injuries, only: %i[create index destroy]
      resources :goals, only: %i[create index update destroy] do
        resources :phases, only: %i[index show]
      end
    end
    get "profiles/me", to: "profiles#show"

    # Catálogos (solo lectura; el CRUD vive en el admin)
    resources :sports, only: :index
    resources :exercises, only: %i[index show]
    resources :recipes, only: %i[index show]

    # Planes de entrenamiento y nutrición
    resources :training_plans, path: "training-plans", only: %i[index show] do
      post :generate, on: :collection
    end
    resources :nutrition_plans, path: "nutrition-plans", only: %i[index show] do
      post :generate, on: :collection
    end

    # The plan as a PDF to print or share (NUTRI-039)
    get "plans/pdf", to: "plan_pdfs#show", as: :plan_pdf

    # Sustituciones (sobrescriben la fila del plan y registran el evento)
    post "session-exercises/:id/substitute", to: "session_exercises#substitute"
    post "meals/:id/substitute", to: "meals#substitute"

    # Mark as done (completion events; idempotent via PUT/DELETE)
    put "session-exercises/:id/completion", to: "session_exercises#complete"
    delete "session-exercises/:id/completion", to: "session_exercises#uncomplete"
    put "sessions/:id/completion", to: "sessions#complete"
    delete "sessions/:id/completion", to: "sessions#uncomplete"
    put "sessions/:id/feedback", to: "session_feedbacks#update"
    delete "sessions/:id/feedback", to: "session_feedbacks#destroy"
    put "meals/:id/completion", to: "meals#complete"
    delete "meals/:id/completion", to: "meals#uncomplete"
    resources :substitutions, only: :index

    # Check-in semanal (ejecuta el motor de ajuste) y seguimiento
    resources :checkins, only: %i[index create] do
      get :prepare, on: :collection
    end
    resources :adjustments, only: :index
    # In-app notices (NUTRI-029)
    get "notices", to: "notices#index"
    put "notices/read_all", to: "notices#read_all"
    put "notices/:id/read", to: "notices#read"
    # Notification preferences by kind and channel (NUTRI-059)
    resource :notification_preferences, only: %i[show update]
    resources :measurements, only: %i[index create]
    resource :progress, only: :show, controller: "progress"

    # Coach platform (NUTRI-043): organizations, members and invitations.
    resources :organizations, only: %i[index show update] do
      resources :memberships, only: %i[index update destroy]
      resources :invitations, only: %i[index create destroy], controller: "organization_invitations"
      # Coach <-> client links (NUTRI-044)
      resources :clients, only: %i[index show create update], controller: "organization_clients" do
        member do
          post :archive
          put "assistants/:user_id", action: :add_assistant, as: :assistant
          delete "assistants/:user_id", action: :remove_assistant
        end
        # Coach-side conversation with the client (NUTRI-060)
        resource :conversation, only: :show, controller: "organization_client_conversations" do
          get :messages
          post :messages, action: :create_message
          put :read
        end
        # The client's calendar: apply blocks, copy, move, undo… (NUTRI-048)
        resource :calendar, only: :show, controller: "client_calendars" do
          post :apply
          post :copy
          post :move
          post "engine-draft", action: :engine_draft, as: :engine_draft
          post :undo
          resources :operations, only: :index, controller: "client_calendar_operations" do
            post :reapply, on: :member
          end
          resources :sessions, only: %i[update destroy], controller: "client_calendar_sessions" do
            put :exercises, on: :member
          end
          resources :meals, only: %i[update destroy], controller: "client_calendar_meals"
        end
      end
      # Inbox of the coach side (NUTRI-060)
      resources :conversations, only: :index, controller: "organization_conversations"
      # Private library of the organization + the global catalog (NUTRI-045)
      { exercises: "library_exercises", recipes: "library_recipes", foods: "library_foods" }.each do |kind, controller|
        resources kind, path: "library/#{kind}", as: "library_#{kind}", controller: controller,
                        only: %i[index show create update destroy] do
          member do
            post :duplicate
            put :favorite, action: :add_favorite
            delete :favorite, action: :remove_favorite
          end
        end
      end
      # Reusable blocks: training (NUTRI-046) and nutrition (NUTRI-047)
      resources :blocks, only: %i[index show create update destroy] do
        collection do
          post :from_session
          post :from_plan_day
        end
        member do
          post :duplicate
          post :scale
          get :schedule, to: "block_schedules#show"
        end
      end
    end
    # The client's conversation with their coach (NUTRI-060)
    resource :conversation, only: :show do
      get :messages
      post :messages, action: :create_message
      put :read
    end
    get "invitations/:token", to: "invitations#show", as: :invitation
    post "invitations/:token/accept", to: "invitations#accept", as: :accept_invitation

    # The client side of the coach link (NUTRI-044)
    get "coach", to: "coach#show"
    delete "coach", to: "coach#destroy"
    get "client-invitations/:code", to: "client_invitations#show", as: :client_invitation
    post "client-invitations/:code/accept", to: "client_invitations#accept", as: :accept_client_invitation
  end

  # Unknown URLs under /admin get the backoffice 404 (NUTRI-102), with the
  # shell of whoever asks. Keep these two routes last.
  match "admin/*path", to: "backoffice/panel/errors#show", via: :all, format: false,
                       constraints: Backoffice::PanelAudience
  match "admin/*path", to: "backoffice/errors#show", via: :all, format: false
end
