# frozen_string_literal: true

module Images
  # Runs a queued image generation (NUTRI-057 previews, NUTRI-058 items), from
  # ImagePreviewJob / ImageItemJob:
  #   1. queued → running + started_at, in one conditional UPDATE (a
  #      duplicate job, or one already timed out by the sweep, does nothing);
  #   2. the sample must still exist (else failed `sample_missing`);
  #   3. one provider call with the stored prompt, negative prompt, model,
  #      aspect ratio and seed (plus the style's current `style_url`); the
  #      image is attached as `image` → succeeded + finished_at.
  # Any provider error (or anything unexpected) → failed `provider_error`,
  # except for an `item` generation with attempts left (MAX_RETRIES): it goes
  # back to `queued` with `attempts` + 1 and the job enqueues it again later.
  # A succeeded item generation waits for review (`review_status: pending`)
  # and every succeeded one records its cost (`ai_usages`, Images::RecordUsage).
  # Never raises. The provider is the stored one (a real provider that lost
  # its key fails rather than silently drawing a fake image); `provider:` is
  # injectable for specs.
  class RunGeneration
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
      @generation.image.attach(io: result.io, filename: "#{@generation.purpose}-#{@generation.id}.#{result.extension}",
                               content_type: result.content_type)
      succeed(result)
    rescue Images::Error => e
      Rails.logger.info("[Images::RunGeneration] #{@generation.id}: #{e.code} #{e.message}")
      retry_or_fail(e)
    rescue StandardError => e
      Rails.error.report(e, handled: true, context: { image_generation_id: @generation.id })
      finish("failed", "provider_error")
    end

    def succeed(result)
      attributes = { seed: result.seed || @generation.seed }
      attributes[:review_status] = "pending" if @generation.item?
      ImageGeneration.transaction do
        finish("succeeded", nil, **attributes)
        RecordUsage.call(@generation)
      end
    end

    # A transient provider failure of an item generation is tried again.
    def retry_or_fail(error)
      return finish("failed", error.code) unless @generation.item? && error.code == "provider_error" &&
                                                 @generation.attempts < ImageGeneration::MAX_RETRIES

      now = Time.current
      ImageGeneration.where(id: @generation.id, status: "running")
                     .update_all([ "status = 'queued', started_at = NULL, attempts = attempts + 1, updated_at = ?", now ])
      @generation.reload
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
