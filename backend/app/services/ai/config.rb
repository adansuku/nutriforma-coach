# frozen_string_literal: true

module Ai
  # Settings of AI generation (NUTRI-055) from config/ai.yml: default model,
  # default monthly token quota, output cap and the price table.
  module Config
    def self.settings
      @settings ||= Rails.application.config_for(:ai)
    end

    def self.default_model
      settings[:model].to_s
    end

    def self.monthly_token_limit
      Integer(settings[:monthly_token_limit])
    end

    def self.max_tokens
      Integer(settings[:max_tokens])
    end

    # { input:, output: } in USD per million tokens, or nil for an unknown model.
    def self.price_for(model)
      price = settings[:prices].to_h.transform_keys(&:to_s)[model.to_s]
      price && { input: price[:input].to_d, output: price[:output].to_d }
    end

    # Estimated cost in USD, rounded to the column's 6 decimals; nil when
    # the model has no price.
    def self.cost_usd(model, input_tokens:, output_tokens:)
      price = price_for(model)
      return unless price

      ((input_tokens * price[:input] + output_tokens * price[:output]) / 1_000_000).round(6)
    end
  end
end
