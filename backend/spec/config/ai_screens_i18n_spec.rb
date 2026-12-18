# frozen_string_literal: true

require "rails_helper"

# NUTRI-055: every text of the AI screens (shared brief form and cards, the
# coach panel's «IA» page and the staff AI review) exists in es and en with
# the same keys.
RSpec.describe "AI screens i18n" do
  subtrees = %w[backoffice.ai backoffice.panel.ai backoffice.ai_review]

  def leaf_keys(tree, prefix = nil)
    tree.flat_map do |key, value|
      path = [ prefix, key ].compact.join(".")
      value.is_a?(Hash) ? leaf_keys(value, path) : [ path ]
    end
  end

  it "keeps the same keys in es and en" do
    subtrees.each do |key|
      es = leaf_keys(I18n.t(key, locale: :es, default: {}))
      en = leaf_keys(I18n.t(key, locale: :en, default: {}))

      expect(es).not_to be_empty, "#{key} is missing in es"
      expect(es).to match_array(en), "#{key} differs between es and en"
    end
  end

  it "has a message for every generation error code in es and en" do
    %i[es en].each do |locale|
      AiGeneration::ERROR_CODES.each do |code|
        expect(I18n.exists?("ai.error_codes.#{code}", locale)).to be(true), "ai.error_codes.#{code} missing in #{locale}"
      end
    end
  end
end
