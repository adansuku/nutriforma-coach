# frozen_string_literal: true

require "rails_helper"

# NUTRI-039: the printed plan has the same texts in every locale and the keys
# built from values exist.
RSpec.describe "printed plan i18n" do
  def leaf_keys(tree, prefix = nil)
    tree.flat_map { |key, value| value.is_a?(Hash) ? leaf_keys(value, "#{prefix}#{key}.") : [ "#{prefix}#{key}" ] }
  end

  it "has the same keys in es and en" do
    expect(leaf_keys(I18n.t("plan_pdf", locale: :es))).to match_array(leaf_keys(I18n.t("plan_pdf", locale: :en)))
  end

  I18n.available_locales.each do |locale|
    it "words every error, kind of content and meal in #{locale}" do
      codes = %w[invalid_dates to_before_from range_too_long invalid_include nothing_planned client_not_active]
      keys = codes.map { |code| "errors.#{code}" } + PlanExport::ERROR_CODES.map { |code| "export_errors.#{code}" } +
             PlanPdf::Request::INCLUDES.map { |part| "title.#{part}" } + Meal::TYPES.map { |type| "meal_types.#{type}" } +
             (Session::TYPES - Sport::SESSION_TYPES).map { |type| "session_types.#{type}" }

      expect(keys.reject { |key| I18n.exists?("plan_pdf.#{key}", locale) }).to be_empty
    end
  end
end
