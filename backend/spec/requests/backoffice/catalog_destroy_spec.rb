# frozen_string_literal: true

require "rails_helper"

# Regression (NUTRI-046): deleting a catalog item still in use used to show
# the "deleted" notice (or fail with a foreign key error); now the item is
# kept and an alert says why.
RSpec.describe "Backoffice catalog deletion", type: :request do
  let(:admin) { Admin.create!(email: "a@test.com", password: "password123", name: "A", role: "operator") }

  before { sign_in admin, scope: :admin }

  def flash_after_redirect
    follow_redirect!
    response.body
  end

  describe "exercises" do
    let(:exercise) { create(:exercise) }

    it "deletes an unused exercise with the notice" do
      delete "/admin/exercises/#{exercise.id}"

      expect(response).to redirect_to("/admin/exercises")
      expect(flash[:notice]).to eq(I18n.t("backoffice.exercises.destroyed"))
      expect(Exercise.exists?(exercise.id)).to be(false)
    end

    it "keeps an exercise used in a block and shows the in-use alert" do
      create(:block_exercise, exercise: exercise)

      delete "/admin/exercises/#{exercise.id}"

      expect(flash[:alert]).to eq(I18n.t("backoffice.exercises.in_use"))
      expect(flash[:notice]).to be_nil
      expect(flash_after_redirect).to include(I18n.t("backoffice.exercises.in_use"))
      expect(Exercise.exists?(exercise.id)).to be(true)
    end

    it "keeps an exercise used in a training plan" do
      create(:session_exercise, exercise: exercise)

      delete "/admin/exercises/#{exercise.id}"

      expect(flash[:alert]).to eq(I18n.t("backoffice.exercises.in_use"))
      expect(Exercise.exists?(exercise.id)).to be(true)
    end
  end

  it "keeps a recipe used in a nutrition plan" do
    recipe = create(:recipe)
    create(:meal, recipe: recipe)

    delete "/admin/recipes/#{recipe.id}"

    expect(response).to redirect_to("/admin/recipes")
    expect(flash[:alert]).to eq(I18n.t("backoffice.recipes.in_use"))
    expect(Recipe.exists?(recipe.id)).to be(true)
  end

  # NUTRI-047
  it "keeps a recipe used in a nutrition block and its rows" do
    recipe = create(:recipe)
    row = create(:block_recipe, recipe: recipe)

    delete "/admin/recipes/#{recipe.id}"

    expect(response).to redirect_to("/admin/recipes")
    expect(flash[:alert]).to eq(I18n.t("backoffice.recipes.in_use"))
    expect(Recipe.exists?(recipe.id)).to be(true)
    expect(BlockRecipe.exists?(row.id)).to be(true)
  end

  it "keeps a food used in a recipe" do
    food = create(:food)
    create(:recipe_food, recipe: create(:recipe), food: food)

    delete "/admin/foods/#{food.id}"

    expect(response).to redirect_to("/admin/foods")
    expect(flash[:alert]).to eq(I18n.t("backoffice.foods.in_use"))
    expect(Food.exists?(food.id)).to be(true)
  end
end
