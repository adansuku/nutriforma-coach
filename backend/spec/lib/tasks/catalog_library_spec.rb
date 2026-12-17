# frozen_string_literal: true

require "rails_helper"

# NUTRI-045 (regression): the catalog seed only ever matches global rows, so a
# coach's private item sharing a name with a seed item is never overwritten.
RSpec.describe "catalog:seed and the private library" do
  it "never overwrites a private item with the same name as a seed item" do
    organization = create(:organization)
    food = create(:food, name: "Huevo", kcal_100g: 1, status: "draft", organization: organization)
    exercise = create(:exercise, :draft, name: "Carrera continua", organization: organization)
    recipe = create(:recipe, :draft, name: "Tortilla de espinacas", kcal: 1, organization: organization)

    seed_catalog!

    expect(food.reload).to have_attributes(kcal_100g: 1.0, status: "draft", organization_id: organization.id)
    expect(exercise.reload).to have_attributes(status: "draft", organization_id: organization.id)
    expect(recipe.reload).to have_attributes(kcal: 1, status: "draft", organization_id: organization.id)
    expect(recipe.recipe_foods).to be_empty
    expect(Food.global.where(name: "Huevo")).to exist
  end

  it "recomputes private recipes when the seed changes a global food's macros" do
    seed_catalog!
    honey = Food.global.find_by!(name: "Miel")
    # The food as an older seed left it.
    honey.update_columns(kcal_100g: 100, carbs_100g: 10)
    organization = create(:organization)
    recipe = create(:recipe, :draft, base_servings: 1, organization: organization)
    create(:recipe_food, recipe: recipe, food: honey, quantity_g: 100)
    Library::RecomputeRecipeMacros.for_recipe(recipe)
    expect(recipe.reload).to have_attributes(kcal: 100, carbs: 10.0)

    seed_catalog!

    expect(honey.reload.kcal_100g).to eq(304.0)
    expect(recipe.reload).to have_attributes(kcal: 304, carbs: 82.4)
  end
end
