# frozen_string_literal: true

module Ai
  # Stores the tokens and estimated cost of one AI call (NUTRI-055). A model
  # without a price (config/ai.yml) costs 0 and logs a warning.
  class RecordUsage
    def self.call(generation, model:, input_tokens:, output_tokens:)
      cost = Config.cost_usd(model, input_tokens: input_tokens, output_tokens: output_tokens)
      Rails.logger.warn("[Ai::RecordUsage] no price for model #{model.inspect}; cost recorded as 0") if cost.nil?

      AiUsage.create!(organization_id: generation.organization_id, ai_generation: generation, model: model.to_s,
                      input_tokens: input_tokens, output_tokens: output_tokens, cost_usd: cost || 0)
    end
  end
end
