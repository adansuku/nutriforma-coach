# frozen_string_literal: true

module Ai
  # Base of the AI client errors (NUTRI-055). Carries the tokens already
  # spent (a refusal or a malformed answer is still billed) so the usage can
  # be recorded, and the generation `error_code` it maps to.
  class Error < StandardError
    attr_reader :input_tokens, :output_tokens, :model

    def initialize(message = nil, input_tokens: 0, output_tokens: 0, model: nil)
      super(message)
      @input_tokens = input_tokens.to_i
      @output_tokens = output_tokens.to_i
      @model = model
    end

    def code
      "client_error"
    end

    def billed?
      (input_tokens + output_tokens).positive?
    end
  end
end
