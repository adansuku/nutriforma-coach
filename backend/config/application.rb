require_relative "boot"

require "rails"
# Pick the frameworks you want:
require "active_model/railtie"
require "active_job/railtie"
require "active_record/railtie"
require "active_storage/engine"
require "action_controller/railtie"
require "action_mailer/railtie"
# require "action_mailbox/engine"
# require "action_text/engine"
require "action_view/railtie"
require "action_cable/engine"
# require "rails/test_unit/railtie"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module Backend
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks])

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")

    # Only loads a smaller set of middleware suitable for API only apps.
    # Middleware like session, flash, cookies can be added back manually.
    # Skip views, helpers and assets when generating a new resource.
    config.api_only = true

    # The API is stateless (JWT), but the admin panel needs sessions, cookies
    # and flash. Insert them BEFORE Warden::Manager so warden can read the
    # admin session (order matters — cookies/session must load first).
    config.middleware.insert_before ActionDispatch::Executor, ActionDispatch::Cookies
    config.middleware.insert_after ActionDispatch::Cookies, ActionDispatch::Session::CookieStore, key: "_nutriforma_admin"
    config.middleware.insert_after ActionDispatch::Session::CookieStore, ActionDispatch::Flash
    # HTML forms can only send GET/POST: Rails forms send PATCH/PUT/DELETE as a
    # hidden `_method` field (sign out, reset password, catalog edits). api_only
    # drops this middleware, so add it back. It only reads form-encoded POST
    # bodies, so JSON API requests are unaffected.
    config.middleware.insert_after ActionDispatch::Flash, Rack::MethodOverride

    # Background jobs vía Sidekiq (ver config/initializers/sidekiq.rb).
    config.active_job.queue_adapter = :sidekiq

    config.time_zone = "Madrid"

    # i18n: todos los mensajes de cara al usuario van por locale.
    # Español por defecto; preparado para añadir más idiomas.
    config.i18n.default_locale = :es
    config.i18n.available_locales = %i[es en]
    config.i18n.load_path += Dir[Rails.root.join("config/locales/**/*.{rb,yml}")]

    # Active Storage (NUTRI-057): image style references and AI image
    # previews. No image processing gem (vips/mini_magick) is installed, so
    # blobs are never analyzed or previewed and variants are disabled: the
    # images are shown as stored. The service is picked per environment
    # (config/storage.yml).
    config.active_storage.analyzers = []
    config.active_storage.previewers = []
    config.active_storage.variant_processor = :disabled
  end
end
