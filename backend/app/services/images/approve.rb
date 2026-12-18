# frozen_string_literal: true

module Images
  # Approves a pending AI image draft of a library item (NUTRI-058): the item
  # gets `image_url` (the permanent absolute URL of the stored image),
  # `image_origin: "ai"` and an `image_credit` («IA · provider model»). The
  # other pending drafts of that item are discarded; the previous image is
  # never deleted (its generation and file stay). The athlete app then shows
  # it, since it already renders the item's `image_url`.
  #
  # Errors: `item_not_found`, `forbidden` (whoever may update the item,
  # Images::Access), `not_reviewable` (not a succeeded pending item
  # generation), `item_invalid`. `actor`: User, SupportActor or Admin.
  # → Result: `generation`, `item`, `error`, `error_message`.
  class Approve
    Result = Data.define(:generation, :item, :error) do
      def success?
        error.nil?
      end

      def error_message
        error && I18n.t("images.errors.#{error}")
      end
    end

    def self.call(generation:, actor:)
      new(generation: generation, actor: actor).call
    end

    def initialize(generation:, actor:)
      @generation = generation
      @actor = actor
    end

    def call
      item = @generation.sample
      return failure(:item_not_found) unless @generation.item? && item
      return failure(:forbidden) unless Access.can_review?(@actor, item)

      error = nil
      # Item first, then generation: two drafts of one item cannot both win.
      item.with_lock do
        @generation.with_lock do
          if reviewable?
            apply(item)
          else
            error = :not_reviewable
          end
        end
      end
      error ? failure(error, item) : Result.new(generation: @generation, item: item, error: nil)
    rescue ActiveRecord::RecordInvalid
      failure(:item_invalid, item)
    end

    private

    def reviewable?
      @generation.status == "succeeded" && @generation.review_status == "pending" && @generation.image.attached?
    end

    def apply(item)
      now = Time.current
      item.trusted_image_url = true
      item.update!(image_url: blob_url, image_origin: "ai", image_credit: credit)
      ImageGeneration.pending_review.for_item(item).where.not(id: @generation.id)
                     .update_all(review_status: "discarded", reviewed_at: now, updated_at: now)
      @generation.update!(review_status: "approved", reviewed_at: now)
    end

    def blob_url
      Rails.application.routes.url_helpers.rails_blob_url(
        @generation.image, **Rails.application.config.action_mailer.default_url_options
      )
    end

    def credit
      I18n.t("images.credit", provider: I18n.t("images.providers.#{@generation.provider}"), model: @generation.model)
    end

    def failure(error, item = nil)
      Result.new(generation: @generation, item: item, error: error)
    end
  end
end
