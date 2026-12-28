# frozen_string_literal: true

# Sidekiq usa Redis. En desarrollo el docker-compose expone Redis en 6381
# (el 6379/6380 pueden estar ocupados por otras apps locales).
redis_url = ENV.fetch("REDIS_URL", "redis://127.0.0.1:6381/0")

Sidekiq.configure_server do |config|
  config.redis = { url: redis_url }
end

Sidekiq.configure_client do |config|
  config.redis = { url: redis_url }
end
