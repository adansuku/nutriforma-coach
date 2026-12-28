# frozen_string_literal: true

module Images
  # Runs a queued style preview (NUTRI-057), from ImagePreviewJob. A preview
  # is an Images::RunGeneration (same claim, provider call and failure rules).
  class RunPreview
    def self.call(generation, provider: nil, env: ENV)
      RunGeneration.call(generation, provider: provider, env: env)
    end
  end
end
