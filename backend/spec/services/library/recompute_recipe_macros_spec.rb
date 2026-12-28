# frozen_string_literal: true

require "rails_helper"

# NUTRI-045: private recipes store macros computed from their foods; global
# recipes keep the hand-entered ones.
RSpec.describe Library::RecomputeRecipeMacros do
  let(:organization) { create(:organization) }
  let(:oats) { create(:food, kcal_100g: 380, protein_100g: 13, carbs_100g: 60, fat_100g: 7, fiber_100g: 10) }
  let(:milk) { create(:food, kcal_100g: 46, protein_100g: 3.4, carbs_100g: 4.8, fat_100g: 1.6, fiber_100g: 0) }

  def private_recipe(base_servings: 1)
    recipe = create(:recipe, organization: organization, base_servings: base_servings)
    create(:recipe_food, recipe: recipe, food: oats, quantity_g: 50)
    create(:recipe_food, recipe: recipe, food: milk, quantity_g: 200)
    recipe
  end

  describe ".for_recipe" do
    it "stores the per-serving macros of a private recipe" do
      recipe = private_recipe(base_servings: 2)

      described_class.for_recipe(recipe)

      # oats 190 kcal + milk 92 kcal = 282 / 2 = 141
      expect(recipe.reload).to have_attributes(kcal: 141, protein: 6.7, carbs: 19.8, fat: 3.4, fiber_g: 2.5)
    end

    it "never touches a global recipe's hand-entered macros" do
      recipe = create(:recipe, kcal: 400, protein: 25)
      create(:recipe_food, recipe: recipe, food: oats, quantity_g: 50)

      expect(described_class.for_recipe(recipe)).to be(false)
      expect(recipe.reload).to have_attributes(kcal: 400, protein: 25.0)
    end

    it "zeroes the macros of a private recipe without ingredients" do
      recipe = create(:recipe, organization: organization)

      described_class.for_recipe(recipe)

      expect(recipe.reload).to have_attributes(kcal: 0, protein: 0.0, carbs: 0.0, fat: 0.0, fiber_g: 0.0)
    end
  end

  describe ".for_food" do
    it "recomputes every private recipe using the food, and no global one" do
      recipe = private_recipe
      described_class.for_recipe(recipe)
      global = create(:recipe, kcal: 400)
      create(:recipe_food, recipe: global, food: oats, quantity_g: 50)

      oats.update!(kcal_100g: 400)
      described_class.for_food(oats)

      # oats 200 kcal + milk 92 kcal
      expect(recipe.reload.kcal).to eq(292)
      expect(global.reload.kcal).to eq(400)
    end

    it "leaves private recipes that do not use the food untouched" do
      recipe = create(:recipe, organization: organization, kcal: 999)
      create(:recipe_food, recipe: recipe, food: milk, quantity_g: 100)

      described_class.for_food(oats)

      expect(recipe.reload.kcal).to eq(999)
    end
  end
end
