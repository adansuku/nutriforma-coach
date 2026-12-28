# frozen_string_literal: true

module Images
  # Providers, models and prices of AI images (NUTRI-057) from
  # config/images.yml. Provider and model ids are strings; prices are USD per
  # image (PROVISIONAL, see the yml).
  module Config
    def self.settings
      @settings ||= Rails.application.config_for(:images)
    end

    # Default monthly image budget of an organization, USD (BigDecimal).
    def self.monthly_budget_usd
      settings[:monthly_budget_usd].to_s.to_d
    end

    # %w[fal openai fake], in the yml order (fal is the default).
    def self.providers
      provider_settings.keys
    end

    def self.default_provider
      providers.first
    end

    def self.provider?(provider)
      provider_settings.key?(provider.to_s)
    end

    # Model ids of a provider ([] for an unknown one).
    def self.models_for(provider)
      provider_setting(provider).fetch(:models, {}).keys.map(&:to_s)
    end

    def self.default_model(provider)
      provider_setting(provider)[:default_model]&.to_s
    end

    # USD per image as a BigDecimal, or nil for an unknown provider/model.
    def self.price_for(provider, model)
      price = provider_setting(provider).fetch(:models, {}).transform_keys(&:to_s)[model.to_s]
      price&.to_d
    end

    # Name of the env variable with the provider's API key (nil for fake).
    def self.key_env(provider)
      provider_setting(provider)[:key_env].presence&.to_s
    end

    def self.supports_seed?(provider)
      provider_setting(provider)[:supports_seed] == true
    end

    def self.provider_settings
      settings[:providers].to_h.transform_keys(&:to_s)
    end
    private_class_method :provider_settings

    def self.provider_setting(provider)
      provider_settings.fetch(provider.to_s, {})
    end
    private_class_method :provider_setting
  end
end
