# frozen_string_literal: true

module Ai
  # Real client over the `anthropic` gem (NUTRI-055): one Messages call with
  # structured output (`output_config.format` json_schema). The JSON lives in
  # the first text block. The SDK already retries transport errors; what
  # still fails becomes an Ai::Error. `sdk` is injectable for unit tests.
  class AnthropicClient
    def initialize(api_key: nil, sdk: nil, max_tokens: Config.max_tokens)
      @sdk = sdk || Anthropic::Client.new(api_key: api_key)
      @max_tokens = max_tokens
    end

    def generate(request)
      message = @sdk.messages.create(**params(request))
      usage = usage_of(message, request)
      raise RefusedError.new("refused", **usage) if message.stop_reason.to_s == "refusal"

      Response.new(data: parse(message, usage), **usage)
    rescue Anthropic::Errors::APIError => e
      raise ClientError, "#{e.class}: #{e.message}"
    end

    private

    def params(request)
      {
        model: request.model,
        max_tokens: @max_tokens,
        system_: request.system,
        messages: [ { role: "user", content: request.prompt } ],
        output_config: { format: { type: "json_schema", schema: request.schema } }
      }
    end

    def usage_of(message, request)
      { input_tokens: message.usage&.input_tokens.to_i, output_tokens: message.usage&.output_tokens.to_i,
        model: (message.model.presence || request.model).to_s }
    end

    def parse(message, usage)
      raise InvalidOutputError.new("truncated", **usage) if message.stop_reason.to_s == "max_tokens"

      text = Array(message.content).find { |block| block.type.to_s == "text" }&.text
      data = JSON.parse(text.to_s)
      raise InvalidOutputError.new("not an object", **usage) unless data.is_a?(Hash)

      data
    rescue JSON::ParserError
      raise InvalidOutputError.new("invalid json", **usage)
    end
  end
end
