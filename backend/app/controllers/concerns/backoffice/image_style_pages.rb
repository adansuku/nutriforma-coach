# frozen_string_literal: true

module Backoffice
  # What the image style screens (NUTRI-057) of the coach panel (an
  # organization's styles, owner only) and of staff (global styles) share:
  # the form's params, the index cards' last previews, the «Se usa ahora»
  # summary, and the edit page's preview panel (sample items within reach,
  # last previews, provider choice) over Images::SaveStyle and
  # Images::StartPreview. Each controller scopes and authorizes first.
  module ImageStylePages
    extend ActiveSupport::Concern

    PREVIEWS_SIZE = 6
    SAMPLES_SIZE = 100
    PERMITTED = [ *Images::SaveStyle::ATTRIBUTES, { reference_images: [], remove_reference_image_ids: [] } ].freeze

    private

    # A missing form counts as an empty one (the model answers 422).
    def style_params
      params.fetch(:image_style, {}).permit(*PERMITTED)
    end

    # A new style of `organization` (nil: global) with the default provider
    # and model; ?item_kind= preselects the kind («Se usa ahora: ninguno»).
    def build_style(organization:, created_by: nil)
      provider = Images::Config.default_provider
      ImageStyle.new(organization: organization, created_by: created_by, provider: provider,
                     model: Images::Config.default_model(provider), aspect_ratio: ImageStyle::ASPECT_RATIOS.first,
                     item_kind: ImageStyle::ITEM_KINDS.include?(params[:item_kind]) ? params[:item_kind] : "recipe")
    end

    # The edit page: the form keeps the submitted values of a 422, while the
    # header and the preview panel read the style as saved.
    def load_edit_page(style)
      @stored_style = style.errors.any? || style.changed? ? ImageStyle.find(style.id) : style
      @reference_images = @stored_style.reference_images_attachments.includes(:blob).order(:created_at).to_a
      @previews = @stored_style.image_generations.previews.recent.includes(:sample).with_attached_image.limit(PREVIEWS_SIZE).to_a
      @samples = sample_scope(@stored_style).order(:name, :id).limit(SAMPLES_SIZE).pluck(:name, :id)
      @choice = Images::Provider.choice(@stored_style.provider)
    end

    # Items a preview may draw, as Images::StartPreview checks them: the
    # organization's library, or the global catalog for a global style.
    def sample_scope(style)
      model = style.sample_model
      style.organization ? model.library_for(style.organization) : model.global
    end

    def start_preview(style, actor)
      Images::StartPreview.call(style: style, sample_type: style.sample_model.name,
                                sample_id: params.dig(:preview, :sample_id), actor: actor)
    end

    # The preview refused (no sample in reach, one already running): the
    # edit page again with the reason in the preview panel.
    def render_preview_error(style, result, template)
      @style = style
      @preview_error = result.error_message
      @selected_sample_id = params.dig(:preview, :sample_id)
      load_edit_page(style)
      render template, status: :unprocessable_content
    end

    # { style id => its last succeeded preview } in one query.
    def last_previews(styles)
      return {} if styles.empty?

      ImageGeneration.previews.where(image_style_id: styles.map(&:id), status: "succeeded")
                     .select("DISTINCT ON (image_generations.image_style_id) image_generations.*")
                     .order(:image_style_id, created_at: :desc, id: :desc)
                     .with_attached_image.index_by(&:image_style_id)
    end

    # Deletes a style; one that drew item images is kept, and the page says so.
    def destroy_style(style, index_path:, edit_path:)
      if style.destroy
        redirect_to index_path, status: :see_other, notice: t("backoffice.image_styles.flash.destroyed", name: style.name)
      else
        redirect_to edit_path, status: :see_other, alert: t("backoffice.image_styles.flash.in_use", name: style.name)
      end
    end

    # «Se usa ahora»: the style each item kind would use (ImageStyle.effective_for).
    def effective_styles(organization)
      ImageStyle::ITEM_KINDS.index_with { |kind| ImageStyle.effective_for(organization, kind) }
    end

    def render_preview_card
      render layout: "turbo_rails/frame" if turbo_frame_request?
    end
  end
end
