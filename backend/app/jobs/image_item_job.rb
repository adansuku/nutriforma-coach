# frozen_string_literal: true

# Runs one queued image generation of a library item (NUTRI-058) through
# Images::RunGeneration. A transient provider failure leaves the generation
# `queued` again (attempts + 1); the job then enqueues itself after a pause.
# Anything else finishes it (succeeded as a pending draft, or failed).
class ImageItemJob < ApplicationJob
  queue_as :default

  RETRY_WAIT = 30.seconds

  def perform(generation_id)
    generation = ImageGeneration.find_by(id: generation_id)
    return unless generation

    Images::RunGeneration.call(generation)
    self.class.set(wait: RETRY_WAIT).perform_later(generation.id) if generation.status == "queued" && generation.attempts.positive?
  end
end
