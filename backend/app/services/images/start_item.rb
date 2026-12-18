# frozen_string_literal: true

module Images
  # Queues an AI image for one library item (NUTRI-058): a draft that never
  # touches the item until someone approves it (Images::Approve).
  #
  # The style is the organization's active one for the item kind, else the
  # global one (ImageStyle.effective_for); `style:` forces one (it must be of
  # the item's kind and its organization or global). The prompt is the style's
  # plus the item (PromptBuilder) and, when given, a variation note («Variation:
  # …», up to 200 characters) for a regeneration. The seed is the style's, or a
  # random one when the style has none or the item already has generations, so
  # a regeneration differs. Provider, model, cost: what actually runs
  # (Images::Provider.choice, the fake without a key).
  #
  # Errors: `item_not_found` (not a Recipe/Exercise), `forbidden` (Images::Access),
  # `invalid_note`, `no_style`, `generation_in_progress` (one at a time per
  # item; a pending draft does not block a regeneration), `quota_exceeded`
  # (monthly image budget, Images::Quota; nothing is queued).
  #
  # `actor`: a User, a SupportActor or a staff Admin. → Result: `generation`
  # (nil on error), `error` and `error_message` (i18n, `images.errors`).
  class StartItem
    Result = Data.define(:generation, :error) do
      def success?
        error.nil?
      end

      def error_message
        error && I18n.t("images.errors.#{error}")
      end
    end

    def self.call(item:, actor:, note: nil, style: nil, batch_id: nil, env: ENV)
      new(item: item, actor: actor, note: note, style: style, batch_id: batch_id, env: env).call
    end

    def initialize(item:, actor:, note: nil, style: nil, batch_id: nil, env: ENV)
      @item = item
      @actor = actor
      @note = note.to_s.strip.presence
      @style = style
      @batch_id = batch_id
      @env = env
    end

    def call
      return failure(:item_not_found) unless ImageStyle::SAMPLE_MODELS.value?(@item.class.name) && @item.persisted?
      return failure(:forbidden) unless Access.can_generate?(@actor, @item)
      return failure(:invalid_note) if @note && @note.length > ImageGeneration::VARIATION_NOTE_MAX

      style = @style || ImageStyle.effective_for(@item.organization, kind)
      return failure(:no_style) unless style && style_applies?(style)

      create(style)
    end

    private

    def kind
      @item.class.name.underscore
    end

    def style_applies?(style)
      style.item_kind == kind && (style.global? || style.organization_id == @item.organization_id)
    end

    def create(style)
      choice = Provider.choice(style.provider, env: @env)
      unit_cost = choice.cost_usd(style.model)
      error = nil
      generation = @item.with_lock do
        if ImageGeneration.for_items.for_item(@item).unfinished.exists?
          error = :generation_in_progress
        elsif !Quota.lock(@item.organization).can_afford?(1, unit_cost: unit_cost)
          error = :quota_exceeded
        else
          ImageGeneration.create!(**attributes(style, choice, unit_cost))
        end
      end
      return failure(error) if error

      ImageItemJob.perform_later(generation.id)
      Result.new(generation: generation, error: nil)
    end

    def attributes(style, choice, unit_cost)
      {
        image_style: style, organization: @item.organization, **author, sample: @item, purpose: "item",
        batch_id: @batch_id, variation_note: @note, provider: choice.used, model: choice.model_for(style.model),
        prompt: prompt(style), negative_prompt: style.negative_prompt.presence, aspect_ratio: style.aspect_ratio,
        seed: seed_for(style, choice.used), estimated_cost_usd: unit_cost, status: "queued"
      }
    end

    def prompt(style)
      [ PromptBuilder.call(style: style, sample: @item), (@note && "Variation: #{@note}") ].compact.join("\n")
    end

    def author
      case @actor
      when SupportActor then { user: nil, admin: @actor.admin }
      when Admin then { user: nil, admin: @actor }
      else { user: @actor, admin: nil }
      end
    end

    def seed_for(style, provider)
      return unless Config.supports_seed?(provider)

      regeneration = ImageGeneration.for_items.for_item(@item).exists?
      (!regeneration && style.seed) || SecureRandom.random_number(ImageStyle::SEED_RANGE.max + 1)
    end

    def failure(error)
      Result.new(generation: nil, error: error)
    end
  end
end
