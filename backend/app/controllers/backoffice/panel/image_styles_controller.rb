# frozen_string_literal: true

module Backoffice
  module Panel
    # «Estilos de imagen» of the organization (NUTRI-057), from «Ajustes»:
    #   GET    /admin/panel/settings/image_styles           cards, «Se usa ahora» per
    #                                                       kind, the active global
    #                                                       styles (read-only) and the
    #                                                       month's preview cost
    #   GET    /admin/panel/settings/image_styles/new       form (?item_kind= preselects)
    #   POST   /admin/panel/settings/image_styles           create → its edit page
    #   GET    /admin/panel/settings/image_styles/:id/edit  form + preview panel
    #   PATCH  /admin/panel/settings/image_styles/:id       update (invalid → 422)
    #   DELETE /admin/panel/settings/image_styles/:id       delete with its previews
    # Only the organization's own styles are reachable (anything else 404),
    # then ImageStylePolicy (`configure_organization`: the owner, or staff in
    # support mode) → 403 page for coaches and assistants. Previews in
    # ImageStylePreviewsController.
    class ImageStylesController < BaseController
      include Backoffice::ImageStylePages

      def index
        authorize current_organization, :index?, policy_class: ImageStylePolicy
        @styles = styles.recent.to_a
        @global_styles = ImageStyle.global.active.order(:item_kind).to_a
        @last_previews = last_previews(@styles + @global_styles)
        @effective = effective_styles(current_organization)
        @monthly_cost = ImageGeneration.previews.monthly_cost_usd(current_organization)
      end

      def new
        authorize current_organization, :create?, policy_class: ImageStylePolicy
        @style = build_style(organization: current_organization)
      end

      def create
        authorize current_organization, :create?, policy_class: ImageStylePolicy
        result = Images::SaveStyle.call(style: build_style(organization: current_organization, created_by: panel_author),
                                        params: style_params)
        @style = result.style
        return render(:new, status: :unprocessable_content) unless result.success?

        audit_resource(@style)
        # Straight to the edit page, where its preview panel lives.
        redirect_to edit_backoffice_panel_image_style_path(@style), status: :see_other,
                                                                    notice: t("backoffice.image_styles.flash.created", name: @style.name)
      end

      def edit
        @style = styles.find(params[:id])
        authorize @style, :update?
        load_edit_page(@style)
      end

      def update
        @style = styles.find(params[:id])
        authorize @style
        result = Images::SaveStyle.call(style: @style, params: style_params)
        unless result.success?
          load_edit_page(@style)
          return render(:edit, status: :unprocessable_content)
        end

        redirect_to edit_backoffice_panel_image_style_path(@style), status: :see_other,
                                                                    notice: t("backoffice.image_styles.flash.updated", name: @style.name)
      end

      def destroy
        style = styles.find(params[:id])
        authorize style
        destroy_style(style, index_path: backoffice_panel_image_styles_path,
                             edit_path: edit_backoffice_panel_image_style_path(style))
        skip_support_audit! unless style.destroyed? # In use: nothing was deleted.
      end

      private

      # The active organization's styles: another organization's (also one
      # of the actor's other organizations) or a global style is 404.
      def styles
        ImageStyle.for_organization(current_organization)
      end
    end
  end
end
