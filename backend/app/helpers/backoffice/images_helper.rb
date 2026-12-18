# frozen_string_literal: true

module Backoffice
  # Display helpers of the image style screens (NUTRI-057), shared by the
  # coach panel (`area` :panel, an organization's styles) and staff (`area`
  # :staff, global styles): where each screen lives, labels of kinds,
  # providers, ratios and statuses, costs in USD and the model options of the
  # form. Every label comes from i18n (`images.*`, `backoffice.image_styles.*`).
  module ImagesHelper
    IMAGE_STYLES_SCOPE = "backoffice.image_styles"

    def image_styles_path_for(area)
      area == :staff ? backoffice_image_styles_path : backoffice_panel_image_styles_path
    end

    def new_image_style_path_for(area, **query)
      area == :staff ? new_backoffice_image_style_path(**query) : new_backoffice_panel_image_style_path(**query)
    end

    def edit_image_style_path_for(style, area)
      area == :staff ? edit_backoffice_image_style_path(style) : edit_backoffice_panel_image_style_path(style)
    end

    # Update and destroy.
    def image_style_path_for(style, area)
      area == :staff ? backoffice_image_style_path(style) : backoffice_panel_image_style_path(style)
    end

    def image_style_previews_path_for(style, area)
      area == :staff ? backoffice_image_style_previews_path(style) : backoffice_panel_image_style_previews_path(style)
    end

    # The card of one preview (what a running card polls).
    def image_preview_path_for(generation, area)
      if area == :staff
        backoffice_image_style_preview_path(generation.image_style_id, generation)
      else
        backoffice_panel_image_style_preview_path(generation.image_style_id, generation)
      end
    end

    def image_kind_label(kind)
      t("images.item_kinds.#{kind}")
    end

    def image_provider_label(provider)
      t("images.providers.#{provider}", default: provider.to_s)
    end

    def image_aspect_label(ratio)
      t("images.aspect_ratios.#{ratio}", default: ratio.to_s)
    end

    # "16:9" → "16 / 9", for the CSS aspect-ratio of frames and swatches.
    def image_aspect_css(ratio)
      ratio.to_s.split(":", 2).join(" / ")
    end

    def image_status_label(status)
      t("images.statuses.#{status}")
    end

    def image_error_label(generation)
      t("images.error_codes.#{generation.error_code || 'provider_error'}")
    end

    # "fal.ai · fal-ai/flux-lora"
    def image_provider_model(provider, model)
      t("#{IMAGE_STYLES_SCOPE}.provider_model", provider: image_provider_label(provider), model: model)
    end

    # "0,035 US$" (three decimals at most: images cost cents).
    def image_usd(amount)
      t("#{IMAGE_STYLES_SCOPE}.usd", amount: number_with_precision(amount || 0, precision: 3, strip_insignificant_zeros: true))
    end

    # The model select: one group per provider, each option with its price;
    # image-style-form shows only the chosen provider's group.
    def image_model_options(style)
      groups = Images::Config.providers.map do |provider|
        default = Images::Config.default_model(provider)
        options = Images::Config.models_for(provider).map do |model|
          label = t("#{IMAGE_STYLES_SCOPE}.form.model_option", model: model,
                                                               price: image_usd(Images::Config.price_for(provider, model)))
          tag.option(label, value: model, selected: style.provider == provider && style.model == model,
                            data: { default: model == default })
        end
        tag.optgroup(safe_join(options), label: image_provider_label(provider), data: { provider: provider })
      end
      safe_join(groups)
    end

    # The decorative image of a style card: its last succeeded preview.
    def image_preview_src(generation)
      generation&.image&.attached? ? rails_blob_path(generation.image, only_path: true) : nil
    end
  end
end
