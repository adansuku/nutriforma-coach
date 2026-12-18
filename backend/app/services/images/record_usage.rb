# frozen_string_literal: true

module Images
  # Stores the cost of one succeeded image generation (NUTRI-058) as an
  # `ai_usages` row: model "provider/model", 0 tokens (the token quota is
  # unaffected) and the estimated cost. Staff generations (no organization)
  # are recorded too.
  class RecordUsage
    def self.call(generation)
      AiUsage.create!(organization_id: generation.organization_id, image_generation: generation,
                      model: "#{generation.provider}/#{generation.model}", input_tokens: 0, output_tokens: 0,
                      cost_usd: generation.estimated_cost_usd)
    end
  end
end
