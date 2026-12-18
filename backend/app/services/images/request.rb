# frozen_string_literal: true

module Images
  # What an image provider is asked (NUTRI-057). `style_url` is the LoRA
  # weights (fal-ai/flux-lora) or style reference URL; `seed` may be nil.
  Request = Data.define(:prompt, :negative_prompt, :model, :aspect_ratio, :seed, :style_url) do
    def initialize(prompt:, model:, aspect_ratio:, negative_prompt: nil, seed: nil, style_url: nil)
      super
    end
  end
end
