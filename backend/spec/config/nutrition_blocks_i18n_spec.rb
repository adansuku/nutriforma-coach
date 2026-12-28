# frozen_string_literal: true

require "rails_helper"

# NUTRI-047: every message the nutrition blocks code can show exists in
# every available locale, and es/en don't drift apart.
RSpec.describe "nutrition blocks i18n" do
  model_errors = {
    "block" => {
      "kind" => %w[not_supported],
      "session_type" => %w[training_only],
      "base" => %w[target_kcal_out_of_range plan_day_outside_week],
      "exercises" => %w[training_only],
      "recipes" => %w[invalid_list outside_library nutrition_only no_kcal empty_plan_day]
    },
    "block_recipe" => {
      "block" => %w[not_nutrition],
      "meal_type" => %w[required_in_day]
    },
    "block_slot" => {
      "day_offset" => %w[day_taken]
    }
  }
  plain_keys = %w[errors.blocks.not_supported blocks.scaled_name backoffice.recipes.in_use]
  attribute_keys = %w[block.recipes] + BlockRecipe.column_names.excluding("id", "block_id", "recipe_id", "created_at",
                                                                          "updated_at").map { |c| "block_recipe.#{c}" } +
                   %w[block_recipe.block block_recipe.recipe]

  def leaf_keys(tree, prefix = nil)
    tree.flat_map do |key, value|
      path = [ prefix, key ].compact.join(".")
      value.is_a?(Hash) ? leaf_keys(value, path) : [ path ]
    end
  end

  %i[es en].each do |locale|
    context "in #{locale}" do
      it "translates every new validation error, API error and attribute name" do
        keys = model_errors.flat_map do |model, attributes|
          attributes.flat_map do |attribute, types|
            types.map { |type| "activerecord.errors.models.#{model}.attributes.#{attribute}.#{type}" }
          end
        end
        keys += plain_keys + attribute_keys.map { |key| "activerecord.attributes.#{key}" }

        expect(keys.reject { |key| I18n.exists?(key, locale) }).to be_empty
      end

      it "renders the scaled name and real block recipe messages without missing translations" do
        I18n.with_locale(locale) do
          expect(I18n.t("blocks.scaled_name", name: "Día", kcal: 2000)).to eq("Día · 2000 kcal")
          row = BlockRecipe.new
          row.errors.add(:meal_type, :required_in_day)
          row.errors.add(:block, :not_nutrition)
          block = Block.new
          block.errors.add(:base, :target_kcal_out_of_range, min: 100, max: 10_000)
          block.errors.add(:recipes, :no_kcal)

          messages = (row.errors.full_messages + block.errors.full_messages).join(" ")
          expect(messages).not_to match(/translation missing/i)
          expect(messages).to include("100").and include("10000")
        end
      end
    end
  end

  it "keeps the same keys in es and en for the block recipe subtrees" do
    %w[activerecord.errors.models.block_recipe activerecord.attributes.block_recipe].each do |key|
      es = leaf_keys(I18n.t(key, locale: :es, default: {}))

      expect(es).not_to be_empty
      expect(es).to match_array(leaf_keys(I18n.t(key, locale: :en, default: {}))), key
    end
  end
end
