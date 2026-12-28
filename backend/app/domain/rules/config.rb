# frozen_string_literal: true

module Rules
  # Loads the editable rules-engine parameters from config/rules_engine.yml.
  # This is the single seam between the engine's logic and the values the
  # expert can tune. Pure Ruby — no Rails/AR dependency (the path is injected).
  class Config
    DEFAULT_PATH = "config/rules_engine.yml"

    class << self
      # Memoized default instance loaded from the app config path.
      def default
        @default ||= load_file(app_config_path)
      end

      # Reset memoization (useful in tests after overriding values).
      def reset!
        @default = nil
      end

      def load_file(path)
        new(YAML.safe_load_file(path, permitted_classes: [ Symbol ], aliases: true))
      end

      private

      def app_config_path
        # Resolve relative to this file so it works without Rails loaded.
        File.expand_path("../../../#{DEFAULT_PATH}", __dir__)
      end
    end

    def initialize(data)
      @data = deep_stringify(data)
    end

    # Fetch a nested value: config.get("calories", "neat_factor").
    def get(*keys)
      keys.map!(&:to_s).reduce(@data) do |acc, key|
        raise KeyError, "Missing rules config: #{keys.join('.')}" unless acc.is_a?(Hash) && acc.key?(key)

        acc[key]
      end
    end

    # Section as a hash: config.section("checkin").
    def section(key)
      get(key)
    end

    private

    def deep_stringify(obj)
      case obj
      when Hash then obj.each_with_object({}) { |(k, v), h| h[k.to_s] = deep_stringify(v) }
      when Array then obj.map { |v| deep_stringify(v) }
      else obj
      end
    end
  end
end
