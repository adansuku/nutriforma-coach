# frozen_string_literal: true

require "rails_helper"

# Texts of the AI images of recipes and exercises (NUTRI-058): every locale
# has the same keys, and every literal key the screens use exists.
RSpec.describe "item images i18n" do
  sources = Rails.root.glob("app/views/backoffice/{images,item_images,item_image_batches,panel/item_images,panel/item_image_batches}/**/*.erb") +
            Rails.root.glob("app/{controllers/backoffice/**/item_image*,controllers/concerns/backoffice/item_image*," \
                            "helpers/backoffice/item_images_helper}.rb")

  def self.flat_keys(hash, prefix)
    hash.flat_map do |key, value|
      path = "#{prefix}.#{key}"
      value.is_a?(Hash) ? flat_keys(value, path) : [ path ]
    end
  end

  it "has the same backoffice.item_images keys in every locale" do
    keys = I18n.available_locales.to_h do |locale|
      [ locale, self.class.flat_keys(I18n.t("backoffice.item_images", locale: locale), "backoffice.item_images").sort ]
    end

    expect(keys.values.uniq.size).to eq(1), lambda {
      keys.map { |locale, list| "#{locale} lacks: #{(keys.values.flatten.uniq - list).join(', ')}" }.join("\n")
    }
  end

  it "finds the sources" do
    expect(sources.size).to be > 10
  end

  I18n.available_locales.each do |locale|
    it "defines in #{locale} every literal key those screens use" do
      used = sources.flat_map { |file| File.read(file).scan(/\bt\(\s*"(backoffice\.item_images\.[\w.]+)"/).flatten }.uniq
      expect(used).not_to be_empty

      missing = used.reject { |key| I18n.exists?(key, locale) }
      expect(missing).to be_empty, "missing in #{locale}: #{missing.join(', ')}"
    end
  end
end
