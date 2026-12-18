# frozen_string_literal: true

module Images
  # Runs a queued image generation (NUTRI-057), from ImagePreviewJob:
  #   1. queued → running + started_at, in one conditional UPDATE (a
  #      duplicate job, or one already timed out by the sweep, does nothing);
  #   2. the sample must still exist (else failed `sample_missing`);
  #   3. one provider call with the stored prompt, negative prompt, model,
  #      aspect ratio and seed (plus the style's current `style_url`); the
  #      image is attached as `image` → succeeded + finished_at.
  # Any provider error (or anything unexpected) → failed `provider_error`.
  # Never raises. The provider is the stored one (a real provider that lost
  # its key fails rather than silently drawing a fake image); `provider:` is
  # injectable for specs.
  class RunPreview
    def self.call(generation, provider: nil, env: ENV)
      new(generation, provider: provider, env: env).call
    end

    def initialize(generation, provider:, env:)
      @generation = generation
      @provider = provider
      @env = env
    end

    def call
      return @generation unless claim

      generate
      @generation
    end

    private

    def claim
      now = Time.current
      claimed = ImageGeneration.where(id: @generation.id, status: "queued")
                               .update_all(status: "running", started_at: now, updated_at: now)
      @generation.reload if claimed == 1
      claimed == 1
    end

    def generate
      return finish("failed", "sample_missing") if @generation.sample.nil?

      result = provider.generate(request)
      @generation.image.attach(io: result.io, filename: "preview-#{@generation.id}.#{result.extension}",
                               content_type: result.content_type)
      finish("succeeded", nil, seed: result.seed || @generation.seed)
    rescue Images::Error => e
      Rails.logger.info("[Images::RunPreview] #{@generation.id}: #{e.code} #{e.message}")
      finish("failed", e.code)
    rescue StandardError => e
      Rails.error.report(e, handled: true, context: { image_generation_id: @generation.id })
      finish("failed", "provider_error")
    end

    def provider
      return @provider if @provider

      choice = Provider.choice(@generation.provider, env: @env)
      raise ProviderError, "#{@generation.provider} is no longer available" if choice.used != @generation.provider

      Provider.build(@generation.provider, env: @env)
    end

    def request
      Request.new(prompt: @generation.prompt, negative_prompt: @generation.negative_prompt, model: @generation.model,
                  aspect_ratio: @generation.aspect_ratio, seed: @generation.seed,
                  style_url: @generation.image_style.style_url)
    end

    def finish(status, error_code, **attributes)
      @generation.update!(status: status, error_code: error_code, finished_at: Time.current, **attributes)
    rescue StandardError => e
      Rails.error.report(e, handled: true, context: { image_generation_id: @generation.id })
      ImageGeneration.where(id: @generation.id).update_all(status: "failed", error_code: "provider_error",
                                                           finished_at: Time.current, updated_at: Time.current)
    end
  end
end
