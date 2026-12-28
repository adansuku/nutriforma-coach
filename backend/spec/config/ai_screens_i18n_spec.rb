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

  # NUTRI-056: every block kind, row rejection reason and plan warning has a
  # text in es and en, and the card/flash texts exist for every kind.
  it "has kind names, card titles and started notices for every kind in es and en" do
    %i[es en].each do |locale|
      AiGeneration::KINDS.each do |kind|
        %W[ai.kinds.#{kind} backoffice.ai.card.title.#{kind}.one backoffice.panel.ai.flash.started.#{kind}.one].each do |key|
          expect(I18n.exists?(key, locale)).to be(true), "#{key} missing in #{locale}"
        end
      end
    end
  end

  it "has a text for every block rejection reason and warning in es and en" do
    reasons = %w[unknown_item injury allergen diet invalid_prescription red_line too_many_new_items too_many_rows invalid_item]
    warnings = { "volume_jump" => { week: 2 }, "sets_above_level" => { session: "A", exercise: "B", sets: 6, max: 4 },
                 "days_per_week_mismatch" => { week: "S", count: 2, expected: 3 },
                 "kcal_off_target" => { day: "L", kcal: 1800, target: 2200 } }

    %i[es en].each do |locale|
      reasons.each do |code|
        expect(I18n.exists?("ai.rejection_reasons.#{code}", locale)).to be(true), "reason #{code} missing in #{locale}"
      end
      warnings.each do |code, params|
        text = I18n.t("ai.warnings.#{code}", locale: locale, **params)
        expect(text).not_to match(/translation missing|%\{/), "warning #{code} broken in #{locale}"
      end
    end
  end
end
