# frozen_string_literal: true

require "rails_helper"

# NUTRI-048: every message the calendar services can show exists in every
# available locale, and es/en don't drift apart.
RSpec.describe "calendar i18n" do
  error_codes = %w[client_not_active invalid_dates until_before_start span_too_long invalid_weekdays invalid_mode
                   invalid_meal_type meal_type_required allergen_conflict nothing_to_apply too_deep nothing_to_undo
                   not_reapplicable invalid_scope invalid_targets nothing_to_copy nothing_to_draft invalid_item_type
                   invalid_position completed_item same_date invalid_sport invalid_exercises exercise_not_available
                   recipe_not_available invalid_servings profile_required unsupported_sport block_required]
  report_keys = %w[calendar.warnings.diet_mismatch calendar.warnings.sport_mismatch calendar.warnings.unfilled_meal
                   calendar.blocked.allergen_conflict] + Meal::TYPES.map { |type| "calendar.meal_types.#{type}" }

  def leaf_keys(tree, prefix = nil)
    tree.flat_map do |key, value|
      path = [ prefix, key ].compact.join(".")
      value.is_a?(Hash) ? leaf_keys(value, path) : [ path ]
    end
  end

  %i[es en].each do |locale|
    it "translates every calendar error and report message in #{locale}" do
      keys = error_codes.map { |code| "errors.calendar.#{code}" } + report_keys

      expect(keys.reject { |key| I18n.exists?(key, locale) }).to be_empty
    end

    it "builds every Calendar::Error message in #{locale} without missing interpolations" do
      I18n.with_locale(locale) do
        messages = error_codes.map { |code| Calendar::Error.new(code, max_days: 364, max: 12, sport: "Boxeo", recipes: "Tortilla").message }

        expect(messages.join(" ")).not_to match(/translation missing|%\{/i)
      end
    end
  end

  it "keeps the same keys in es and en" do
    %w[errors.calendar calendar activerecord.attributes.session activerecord.attributes.session_exercise].each do |key|
      expect(leaf_keys(I18n.t(key, locale: :es))).to match_array(leaf_keys(I18n.t(key, locale: :en))), key
    end
  end
end
