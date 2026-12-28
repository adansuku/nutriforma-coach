# frozen_string_literal: true

require "rails_helper"

RSpec.describe RecipeFood, type: :model do
  it "has a valid factory" do
    expect(build(:recipe_food)).to be_valid
  end

  # NUTRI-045: a recipe only uses global foods or foods of its own organization.
  describe "food scope" do
    let(:organization) { create(:organization) }

    it "lets a private recipe use a global food" do
      recipe = create(:recipe, organization: organization)

      expect(build(:recipe_food, recipe: recipe, food: create(:food))).to be_valid
    end

    it "lets a private recipe use a food of its own organization" do
      recipe = create(:recipe, organization: organization)
      food = create(:food, organization: organization)

      expect(build(:recipe_food, recipe: recipe, food: food)).to be_valid
    end

    it "rejects a food of another organization" do
      recipe = create(:recipe, organization: organization)
      food = create(:food, :private_item)
      recipe_food = build(:recipe_food, recipe: recipe, food: food)

      expect(recipe_food).not_to be_valid
      expect(recipe_food.errors.details[:food]).to include(error: :outside_library)
    end

    it "rejects a private food in a global recipe" do
      recipe_food = build(:recipe_food, recipe: create(:recipe), food: create(:food, organization: organization))

      expect(recipe_food).not_to be_valid
      expect(recipe_food.errors.full_messages.to_sentence)
        .to eq("El alimento debe ser del catálogo global o de la biblioteca de la organización de la receta")
    end
  end
end
