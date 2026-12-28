# frozen_string_literal: true

module Images
  # Base of the AI image errors (NUTRI-057). `code` is the generation
  # `error_code` it maps to (labels under `images.error_codes`).
  class Error < StandardError
    def code
      "provider_error"
    end
  end
end
