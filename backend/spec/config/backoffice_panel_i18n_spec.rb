# frozen_string_literal: true

require "rails_helper"

# Texts of the coach panel in the backoffice (NUTRI-073). Request specs raise
# on any missing translation rendered (config.i18n.raise_on_missing_translations
# in the test environment); this covers what they may not render: every
# locale has the same panel keys, and every literal key the panel's views,
# helpers and controllers use exists.
RSpec.describe "backoffice coach panel i18n" do
  roots = %w[backoffice.panel backoffice.auth]
  sources = Rails.root.glob("app/{views/backoffice/panel,views/layouts/backoffice,helpers/backoffice," \
                            "controllers/backoffice/panel,controllers/concerns/backoffice/panel," \
                            "controllers/admins}/**/*.{rb,erb}") +
            [ Rails.root.join("app/views/layouts/backoffice.html.erb") ]

  def self.flat_keys(hash, prefix)
    hash.flat_map do |key, value|
      path = "#{prefix}.#{key}"
      value.is_a?(Hash) ? flat_keys(value, path) : [ path ]
    end
  end

  it "parses every locale file" do
    Rails.root.glob("config/locales/**/*.yml").each do |file|
      expect { YAML.safe_load_file(file, aliases: true) }.not_to raise_error, "#{file} does not parse"
    end
  end

  roots.each do |root|
    it "has the same #{root} keys in every available locale" do
      keys = I18n.available_locales.to_h do |locale|
        [ locale, self.class.flat_keys(I18n.t(root, locale: locale), root).sort ]
      end

      expect(keys.values.uniq.size).to eq(1), lambda {
        keys.map { |locale, list| "#{locale} lacks: #{(keys.values.flatten.uniq - list).join(', ')}" }.join("\n")
      }
    end
  end

  it "finds the panel's sources" do
    expect(sources.size).to be > 20
  end

  I18n.available_locales.each do |locale|
    it "defines in #{locale} every literal key the panel uses" do
      used = sources.flat_map { |file| File.read(file).scan(/\bt\(\s*"([a-z_][\w.]*)"/).flatten }.uniq
      expect(used).not_to be_empty

      missing = used.reject { |key| I18n.exists?(key, locale) }
      expect(missing).to be_empty
    end
  end
end
