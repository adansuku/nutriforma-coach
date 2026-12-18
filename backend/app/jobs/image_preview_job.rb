# frozen_string_literal: true

# Runs one queued image style preview (NUTRI-057) through
# Images::RunPreview. No retry: RunPreview always finishes the generation
# (failed with an error code when the provider breaks).
class ImagePreviewJob < ApplicationJob
  queue_as :default

  def perform(generation_id)
    generation = ImageGeneration.find_by(id: generation_id)
    Images::RunPreview.call(generation) if generation
  end
end
