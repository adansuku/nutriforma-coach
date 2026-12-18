# frozen_string_literal: true

module Ai
  # Transport or API failure (network, auth, rate limit, server error) once
  # the SDK has exhausted its own retries.
  class ClientError < Error; end
end
