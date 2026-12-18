# frozen_string_literal: true

module Images
  # Picks the image provider (NUTRI-057), same rule as Ai::Client: the real
  # one only when its API key (Images::Config.key_env) is set and never in
  # test; otherwise Images::FakeProvider. Every provider answers
  # `name` and `generate(Images::Request) → Images::Result`, raising
  # Images::ProviderError.
  #
  # `choice` tells the UI which provider is actually used and why, before
  # anything is launched («Proveedor de prueba: falta FAL_KEY»).
  module Provider
    # requested: the style's provider; used: the one that will run;
    # reason: nil, :missing_key or :test_env (labels under
    # `images.provider_fallback`); key_env: the env variable it needs.
    Choice = Data.define(:requested, :used, :reason, :key_env) do
      def fallback?
        !reason.nil?
      end

      # The model that will actually run: the fake's own when falling back.
      def model_for(requested_model)
        fallback? ? Config.default_model(used) : requested_model.to_s
      end

      # «Proveedor de prueba: falta FAL_KEY», or nil when nothing falls back.
      def fallback_message
        fallback? ? I18n.t("images.provider_fallback.#{reason}", key: key_env) : nil
      end

      # USD per image of what will actually run (BigDecimal, 0 if unpriced).
      def cost_usd(requested_model)
        Config.price_for(used, model_for(requested_model)) || BigDecimal("0")
      end
    end

    REAL = { "fal" => FalProvider, "openai" => OpenaiProvider }.freeze

    def self.choice(provider, env: ENV)
      provider = provider.to_s
      key_env = Config.key_env(provider)
      return Choice.new(requested: provider, used: FakeProvider::NAME, reason: nil, key_env: nil) unless REAL.key?(provider)
      return Choice.new(requested: provider, used: FakeProvider::NAME, reason: :test_env, key_env: key_env) if Rails.env.test?
      return Choice.new(requested: provider, used: FakeProvider::NAME, reason: :missing_key, key_env: key_env) if env[key_env].blank?

      Choice.new(requested: provider, used: provider, reason: nil, key_env: key_env)
    end

    def self.build(provider, env: ENV, http: Http.new)
      choice = choice(provider, env: env)
      return FakeProvider.new if choice.fallback? || !REAL.key?(choice.used)

      REAL.fetch(choice.used).new(api_key: env[choice.key_env], http: http)
    end
  end
end
