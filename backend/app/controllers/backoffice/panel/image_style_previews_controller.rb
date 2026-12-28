# frozen_string_literal: true

module Backoffice
  module Panel
    # Previews of an organization's image style (NUTRI-057) on a library item:
    #   POST /admin/panel/settings/image_styles/:image_style_id/previews
    #        Images::StartPreview → back to the style's edit page, where the
    #        new card polls; a sample out of reach or a preview already
    #        running → 422 with the edit page and the reason
    #   GET  /admin/panel/settings/image_styles/:image_style_id/previews/:id
    #        one preview's card (as a Turbo Frame while it polls)
    # Scope and permissions as ImageStylesController (ImageStylePolicy#preview?).
    class ImageStylePreviewsController < BaseController
      include Backoffice::ImageStylePages

      def create
        style = find_style
        result = start_preview(style, panel_actor)
        return render_preview_error(style, result, "backoffice/panel/image_styles/edit") unless result.success?

        audit_resource(result.generation)
        redirect_to edit_backoffice_panel_image_style_path(style), status: :see_other,
                                                                   notice: t("backoffice.image_styles.flash.preview_started")
      end

      def show
        @style = find_style
        @generation = @style.image_generations.previews.find(params[:id])
        render_preview_card
      end

      private

      def find_style
        style = ImageStyle.for_organization(current_organization).find(params[:image_style_id])
        authorize style, :preview?
        style
      end
    end
  end
end
