# frozen_string_literal: true

require "rails_helper"

# NUTRI-057: every text of the image style screens (coach panel and staff)
# exists in es and en with the same keys, and every value the screens label
# (kinds, providers, ratios, statuses, error codes) has a text.
RSpec.describe "Image style screens i18n" do
  def leaf_keys(tree, prefix = nil)
    tree.flat_map do |key, value|
      path = [ prefix, key ].compact.join(".")
      value.is_a?(Hash) ? leaf_keys(value, path) : [ path ]
    end
  end

  it "keeps the same keys in es and en" do
    %w[backoffice.image_styles images].each do |key|
      es = leaf_keys(I18n.t(key, locale: :es, default: {}))
      en = leaf_keys(I18n.t(key, locale: :en, default: {}))

      expect(es).not_to be_empty, "#{key} is missing in es"
      expect(es).to match_array(en), "#{key} differs between es and en"
    end
  end

  it "labels every kind, provider, ratio, status and error code, plus the nav and settings entries" do
    keys = ImageStyle::ITEM_KINDS.map { |kind| "images.item_kinds.#{kind}" } +
           Images::Config.providers.flat_map { |provider| [ "images.providers.#{provider}", "backoffice.image_styles.form.hints.provider.#{provider}" ] } +
           ImageStyle::ASPECT_RATIOS.map { |ratio| "images.aspect_ratios.#{ratio}" } +
           ImageGeneration::STATUSES.map { |status| "images.statuses.#{status}" } +
           ImageGeneration::ERROR_CODES.map { |code| "images.error_codes.#{code}" } +
           %w[backoffice.rail.image_styles backoffice.panel.settings.image_styles backoffice.panel.settings.image_styles_link]

    %i[es en].each do |locale|
      keys.each { |key| expect(I18n.exists?(key, locale)).to be(true), "#{key} missing in #{locale}" }
    end
  end
end
