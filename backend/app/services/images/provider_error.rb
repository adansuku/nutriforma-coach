# frozen_string_literal: true

module Images
  # The provider failed: transport error, timeout, non-2xx status or an
  # answer without a usable image.
  class ProviderError < Error; end
end
