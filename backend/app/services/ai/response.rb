# frozen_string_literal: true

module Ai
  # An AI client's answer (NUTRI-055): the parsed structured output (`data`,
  # a Hash with string keys) and the tokens it cost.
  Response = Data.define(:data, :input_tokens, :output_tokens, :model)
end
