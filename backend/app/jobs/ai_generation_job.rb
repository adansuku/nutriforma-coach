# frozen_string_literal: true

# Runs one queued AI generation (NUTRI-055) through Ai::RunGeneration. No
# retry: the SDK already retries transport errors and RunGeneration always
# finishes the generation (failed with an error code when something breaks).
class AiGenerationJob < ApplicationJob
  queue_as :default

  def perform(generation_id)
    generation = AiGeneration.find_by(id: generation_id)
    Ai::RunGeneration.call(generation) if generation
  end
end
