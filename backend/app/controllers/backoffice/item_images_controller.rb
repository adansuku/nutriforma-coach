# frozen_string_literal: true

module Backoffice
  # AI images of the global recipes and exercises (NUTRI-058), for staff: see
  # Backoffice::ItemImagePages for the routes. Only the global catalog is
  # reachable (an organization's item or draft is 404); with the global style
  # staff have no monthly budget.
  class ItemImagesController < BaseController
    include Backoffice::ItemImagePages

    private

    def image_actor
      current_admin
    end

    def image_area
      :staff
    end

    def find_image_item
      kind_model.global.find(params[:item_id])
    end

    def image_generations
      ImageGeneration.for_items.global
    end

    def authorize_images(_item = nil); end
  end
end
