# frozen_string_literal: true

module Ai
  # Picks the AI client (NUTRI-055): the real Anthropic API when
  # ANTHROPIC_API_KEY is set (never in test), otherwise the deterministic
  # FakeClient, so development works without a key. Both answer
  # `generate(Ai::Request) → Ai::Response` and raise Ai::Error subclasses.
  module Client
    def self.build(env: ENV)
      api_key = env["ANTHROPIC_API_KEY"]
      return FakeClient.new if api_key.blank? || Rails.env.test?

      AnthropicClient.new(api_key: api_key)
    end
  end
end
