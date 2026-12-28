# frozen_string_literal: true

require "rails_helper"

# NUTRI-047: the nutrition kinds of Block, and recipes used by blocks.
RSpec.describe Block, type: :model do
  let(:organization) { create(:organization) }

  it "tells leaves with recipes, nutrition kinds and composites apart" do
    kinds = Block::KINDS.index_with { |kind| build(:block, kind: kind) }

    expect(kinds.select { |_, block| block.recipe_leaf? }.keys).to eq(%w[meal nutrition_day])
    expect(kinds.select { |_, block| block.nutrition? }.keys).to eq(%w[meal nutrition_day nutrition_week])
    expect(kinds.select { |_, block| block.composite? }.keys).to eq(%w[training_week training_program nutrition_week])
    expect(kinds.select { |_, block| block.session? }.keys).to eq(%w[training_session])
  end

  it "keeps session_type for the training kinds only" do
    block = build(:block, :nutrition_day, organization: organization, sport: "trail", session_type: "long_run")

    expect(block).not_to be_valid
    expect(block.errors.details[:session_type]).to eq([ { error: :training_only } ])
    expect(build(:block, organization: organization, sport: "trail", session_type: "long_run")).to be_valid
  end

  it "takes a sport on any nutrition kind" do
    expect(build(:block, :meal, organization: organization, sport: "trail")).to be_valid
  end

  it "orders its recipe rows by position" do
    day = create(:block, :nutrition_day, organization: organization)
    second = create(:block_recipe, block: day, position: 1)
    first = create(:block_recipe, block: day, position: 0)

    expect(day.reload.block_recipes).to eq([ first, second ])
  end

  describe "a recipe used by a block" do
    it "can't be destroyed and keeps its rows" do
      recipe = create(:recipe, organization: organization)
      row = create(:block_recipe, recipe: recipe)

      expect(Library::DestroyItem.call(recipe)).to be(false)
      expect(Recipe.exists?(recipe.id)).to be(true)
      expect(BlockRecipe.exists?(row.id)).to be(true)
    end

    it "is refused by the database too" do
      recipe = create(:recipe)
      create(:block_recipe, recipe: recipe)

      expect { Recipe.where(id: recipe.id).delete_all }.to raise_error(ActiveRecord::InvalidForeignKey)
    end
  end

  # NUTRI-052
  describe "target" do
    it "normalizes the target of a nutrition block and stores it" do
      block = create(:block, :nutrition_day, organization: organization, target: { kcal: "2400", protein: "150", fat: "" })

      expect(block.reload.target).to eq("kcal" => 2400, "protein" => 150.0)
      block.update!(target: { kcal: "" })
      expect(block.reload.target).to be_nil
    end

    it "validates the target with localized messages" do
      block = build(:block, :meal, organization: organization, target: { kcal: 50, sugar: 1 })

      expect(block).not_to be_valid
      expect(block.errors.details[:target].pluck(:error)).to eq(%i[unknown_keys kcal_out_of_range])
      expect(block.errors.full_messages.join).not_to match(/translation missing/i)
    end

    it "is not supported on training blocks" do
      block = build(:block, organization: organization, target: { kcal: 2000 })

      expect(block).not_to be_valid
      expect(block.errors.details[:target]).to eq([ { error: :not_supported } ])
      expect(build(:block, organization: organization, target: nil)).to be_valid
    end
  end
end
