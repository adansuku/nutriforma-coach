# frozen_string_literal: true

module Images
  # Queues a preview of an image style on a sample library item (NUTRI-057).
  # Authorization happens before (ImageStylePolicy, or the staff backoffice
  # for global styles).
  #
  # The sample must match the style's item kind and be within reach: the
  # organization's library (`library_for`) for an organization style, the
  # global catalog for a global style; otherwise `sample_not_found`. Only one
  # preview of a style runs at a time (`preview_in_progress`), and it needs
  # room in the organization's monthly image budget (`quota_exceeded`,
  # Images::Quota, NUTRI-058; staff have none). The
  # generation stores the provider and model actually used (Images::Provider
  # .choice: the fake without a key), the built prompt, the negative prompt,
  # aspect ratio, seed (the style's, or a random one so it can be repeated;
  # nil for providers that ignore it) and the estimated cost, then
  # ImagePreviewJob is enqueued.
  #
  # `actor`: the coach (User), staff in support mode (SupportActor → its
  # admin) or a staff Admin. → Result: `generation` (nil on error), `error`
  # (nil or one of ERRORS) and `error_message`.
  class StartPreview
    ERRORS = %i[sample_not_found preview_in_progress quota_exceeded].freeze

    Result = Data.define(:generation, :error) do
      def success?
        error.nil?
      end

      def error_message
        error && I18n.t("images.errors.#{error}")
      end
    end

    def self.call(style:, sample_type:, sample_id:, actor:, env: ENV)
      new(style: style, sample_type: sample_type, sample_id: sample_id, actor: actor, env: env).call
    end

    def initialize(style:, sample_type:, sample_id:, actor:, env: ENV)
      @style = style
      @sample_type = sample_type.to_s
      @sample_id = sample_id.to_s
      @actor = actor
      @env = env
    end

    def call
      sample = find_sample
      return failure(:sample_not_found) unless sample

      error = nil
      generation = @style.with_lock do
        if @style.image_generations.previews.unfinished.exists?
          error = :preview_in_progress
        elsif !Quota.lock(@style.organization).can_afford?(1, unit_cost: Quota.unit_cost(@style, env: @env))
          error = :quota_exceeded
        else
          ImageGeneration.create!(**attributes(sample))
        end
      end
      return failure(error) if error

      ImagePreviewJob.perform_later(generation.id)
      Result.new(generation: generation, error: nil)
    end

    private

    def find_sample
      model = @style.sample_model
      return unless @sample_type == model.name && @sample_id.present?

      scope = @style.organization ? model.library_for(@style.organization) : model.global
      scope.find_by(id: @sample_id)
    end

    def attributes(sample)
      choice = Provider.choice(@style.provider, env: @env)
      {
        image_style: @style, organization: @style.organization, **author,
        sample: sample, provider: choice.used, model: choice.model_for(@style.model),
        prompt: PromptBuilder.call(style: @style, sample: sample), negative_prompt: @style.negative_prompt.presence,
        aspect_ratio: @style.aspect_ratio, seed: seed_for(choice.used),
        estimated_cost_usd: choice.cost_usd(@style.model), status: "queued"
      }
    end

    def author
      case @actor
      when SupportActor then { user: nil, admin: @actor.admin }
      when Admin then { user: nil, admin: @actor }
      else { user: @actor, admin: nil }
      end
    end

    def seed_for(provider)
      return unless Config.supports_seed?(provider)

      @style.seed || SecureRandom.random_number(ImageStyle::SEED_RANGE.max + 1)
    end

    def failure(error)
      Result.new(generation: nil, error: error)
    end
  end
end
