# frozen_string_literal: true

module Ai
  # The answer is not the JSON object the schema asks for (no text block,
  # invalid JSON, truncated by max_tokens).
  class InvalidOutputError < Error
    def code
      "invalid_output"
    end
  end
end
