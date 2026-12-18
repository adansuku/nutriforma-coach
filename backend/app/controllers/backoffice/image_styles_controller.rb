# frozen_string_literal: true

module Backoffice
  # Global image styles (NUTRI-057): the styles of the Nutriforma catalog,
  # used by organizations without an active style of their own.
  #   GET    /admin/image_styles           cards, «Se usa ahora» per kind, the
  #                                        month's cost of global previews
  #   GET    /admin/image_styles/new       form (?item_kind= preselects)
  #   POST   /admin/image_styles           create → its edit page
  #   GET    /admin/image_styles/:id/edit  form + preview panel
  #   PATCH  /admin/image_styles/:id       update (invalid → 422)
  #   DELETE /admin/image_styles/:id       delete with its previews
  # Any signed-in Admin (BaseController); only global styles are reachable
  # (an organization's style is 404). Previews in ImageStylePreviewsController.
  class ImageStylesController < BaseController
    include Backoffice::ImageStylePages

    def index
      @styles = ImageStyle.global.recent.to_a
      @last_previews = last_previews(@styles)
      @effective = effective_styles(nil)
      @monthly_cost = ImageGeneration.monthly_cost_usd(nil)
    end

    def new
      @style = build_style(organization: nil)
    end

    def create
      result = Images::SaveStyle.call(style: build_style(organization: nil), params: style_params)
      @style = result.style
      return render(:new, status: :unprocessable_content) unless result.success?

      redirect_to edit_backoffice_image_style_path(@style), status: :see_other,
                                                            notice: t("backoffice.image_styles.flash.created", name: @style.name)
    end

    def edit
      @style = ImageStyle.global.find(params[:id])
      load_edit_page(@style)
    end

    def update
      @style = ImageStyle.global.find(params[:id])
      result = Images::SaveStyle.call(style: @style, params: style_params)
      unless result.success?
        load_edit_page(@style)
        return render(:edit, status: :unprocessable_content)
      end

      redirect_to edit_backoffice_image_style_path(@style), status: :see_other,
                                                            notice: t("backoffice.image_styles.flash.updated", name: @style.name)
    end

    def destroy
      style = ImageStyle.global.find(params[:id])
      style.destroy!
      redirect_to backoffice_image_styles_path, status: :see_other,
                                                notice: t("backoffice.image_styles.flash.destroyed", name: style.name)
    end
  end
end
