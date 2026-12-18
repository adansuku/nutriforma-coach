# frozen_string_literal: true

module Backoffice
  # Previews of a global image style (NUTRI-057) on a global catalog item:
  #   POST /admin/image_styles/:image_style_id/previews      Images::StartPreview
  #        → back to the edit page (refused → 422 with the reason)
  #   GET  /admin/image_styles/:image_style_id/previews/:id  one preview's card
  #        (as a Turbo Frame while it polls)
  # Any signed-in Admin; only global styles are reachable (else 404).
  class ImageStylePreviewsController < BaseController
    include Backoffice::ImageStylePages

    def create
      style = ImageStyle.global.find(params[:image_style_id])
      result = start_preview(style, current_admin)
      return render_preview_error(style, result, "backoffice/image_styles/edit") unless result.success?

      redirect_to edit_backoffice_image_style_path(style), status: :see_other,
                                                           notice: t("backoffice.image_styles.flash.preview_started")
    end

    def show
      @style = ImageStyle.global.find(params[:image_style_id])
      @generation = @style.image_generations.previews.find(params[:id])
      render_preview_card
    end
  end
end
