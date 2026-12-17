# frozen_string_literal: true

require "rails_helper"

# NUTRI-046: every message the blocks code can show (API errors, validation
# errors added by the models and services, kind names, backoffice alerts)
# must exist in every available locale, and es/en must not drift apart.
RSpec.describe "blocks i18n" do
  # Errors added with `errors.add(attribute, type)` in Block, BlockExercise,
  # BlockSlot and Blocks::SaveBlock / ReplaceExercises / ReplaceSlots.
  model_errors = {
    "block" => {
      "kind" => %w[immutable not_supported],
      "version" => %w[invalid],
      "tags" => %w[too_many too_long],
      "exercises" => %w[invalid_list outside_library],
      "slots" => %w[invalid_list outside_organization cycle too_deep]
    },
    "block_exercise" => {
      "block" => %w[not_a_session],
      "metrics" => %w[invalid invalid_values]
    },
    "block_slot" => {
      "parent_block" => %w[not_composite],
      "child_block" => %w[itself other_organization wrong_kind],
      "day_offset" => %w[outside_week not_week_start]
    }
  }
  plain_keys = %w[
    errors.blocks.in_use errors.blocks.stale_version errors.blocks.too_deep
    errors.library.in_use activerecord.errors.messages.unknown_values
    backoffice.exercises.in_use backoffice.recipes.in_use backoffice.foods.in_use
  ] + Block::KINDS.map { |kind| "blocks.kinds.#{kind}" }
  # Subtrees added by the ticket: same leaf keys in every locale.
  subtrees = %w[
    errors.blocks blocks.kinds
    activerecord.errors.models.block activerecord.errors.models.block_exercise activerecord.errors.models.block_slot
    activerecord.attributes.block activerecord.attributes.block_exercise activerecord.attributes.block_slot
  ]

  def leaf_keys(tree, prefix = nil)
    tree.flat_map do |key, value|
      path = [ prefix, key ].compact.join(".")
      value.is_a?(Hash) ? leaf_keys(value, path) : [ path ]
    end
  end

  def subtree(locale, key)
    I18n.t(key, locale: locale, default: {})
  end

  %i[es en].each do |locale|
    context "in #{locale}" do
      it "translates every validation error of blocks, block exercises and block slots" do
        missing = model_errors.flat_map do |model, attributes|
          attributes.flat_map do |attribute, types|
            types.map { |type| "activerecord.errors.models.#{model}.attributes.#{attribute}.#{type}" }
          end
        end.reject { |key| I18n.exists?(key, locale) }

        expect(missing).to be_empty
      end

      it "translates the API errors, kind names and backoffice alerts" do
        expect(plain_keys.reject { |key| I18n.exists?(key, locale) }).to be_empty
      end

      it "translates the attribute names used in full messages" do
        missing = model_errors.flat_map do |model, attributes|
          attributes.keys.map { |attribute| "activerecord.attributes.#{model}.#{attribute}" }
        end.reject { |key| I18n.exists?(key, locale) }

        expect(missing).to be_empty
      end

      it "renders real block validation messages without missing translations" do
        I18n.with_locale(locale) do
          block = Block.new(kind: "training_week", name: "W", organization: build(:organization))
          block.errors.add(:slots, :cycle)
          slot = BlockSlot.new(parent_block: block, child_block: Block.new(kind: "training_week"))
          slot.errors.add(:child_block, :wrong_kind, kind: Block.kind_name("training_week"))
          row = BlockExercise.new
          row.errors.add(:metrics, :invalid_values, value: "pace")

          messages = block.errors.full_messages + slot.errors.full_messages + row.errors.full_messages
          expect(messages.join(" ")).not_to match(/translation missing/i)
        end
      end
    end
  end

  it "keeps the same keys in es and en for every blocks subtree" do
    subtrees.each do |key|
      es = leaf_keys(subtree(:es, key))
      en = leaf_keys(subtree(:en, key))

      expect(es).not_to be_empty, "#{key} is missing in es"
      expect(es).to match_array(en), "#{key} differs between es and en"
    end
  end
end
