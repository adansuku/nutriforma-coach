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
end
