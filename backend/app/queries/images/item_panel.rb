# frozen_string_literal: true

module Images
  # What the «Imagen con IA» panel of an item's edit screen shows (NUTRI-058):
  # the style that would run, what it costs and what is left of the month's
  # budget, what the actor may do (Images::Access) and the item's latest
  # image generations. Read-only: the actions go through the Images services.
  class ItemPanel
    GENERATIONS_SIZE = 6

    attr_reader :item, :actor

    def initialize(item:, actor:)
      @item = item
      @actor = actor
    end

    def kind
      item.class.name.underscore
    end

    def can_generate?
      Access.can_generate?(actor, item)
    end

    # Whether the actor reaches generation at all, even if not for this item
    # (an assistant over a published item): to explain instead of hide.
    def generate_reach?
      Access.generate_reach(actor, item.organization).present?
    end

    def style
      return @style if defined?(@style)

      @style = ImageStyle.effective_for(item.organization, kind)
    end

    def choice
      @choice ||= style && Provider.choice(style.provider)
    end

    def unit_cost
      choice&.cost_usd(style.model) || 0
    end

    def quota
      @quota ||= Quota.new(item.organization)
    end

    def busy?
      scope.unfinished.exists?
    end

    def generations
      @generations ||= scope.recent.includes(:image_style).with_attached_image.limit(GENERATIONS_SIZE).to_a
    end

    private

    def scope
      ImageGeneration.for_items.for_item(item)
    end
  end
end
