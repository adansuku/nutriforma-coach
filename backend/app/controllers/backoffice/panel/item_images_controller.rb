# frozen_string_literal: true

module Backoffice
  module Panel
    # AI images of the organization's recipes and exercises (NUTRI-058): the
    # «Imagen con IA» panel of their edit screens posts here, and the «Borradores
    # de imagen» screen lists what waits for review. See Backoffice::ItemImagePages
    # for the routes. Scope first (another organization's item or draft → 404),
    # then LibraryItemPolicy (any member sees the library) and Images::Access in
    # the services (generate_ai, update permission on the item → 403 page).
    class ItemImagesController < BaseController
      include Backoffice::ItemImagePages

      private

      def image_actor
        panel_actor
      end

      def image_area
        :panel
      end

      def find_image_item
        kind_model.library_for(current_organization).find(params[:item_id])
      end

      def image_generations
        ImageGeneration.for_items.for_organization(current_organization)
      end

      def authorize_images(item = nil)
        authorize LibraryItemPolicy::Context.new(organization: current_organization, item: item), item ? :show? : :index?
      end

      def audit_image(record)
        audit_resource(record)
      end

      def skip_image_audit
        skip_support_audit!
      end
    end
  end
end
