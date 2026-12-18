# frozen_string_literal: true

module Ai
  # The model declined the request (`stop_reason: refusal`).
  class RefusedError < Error
    def code
      "refused"
    end
  end
end
