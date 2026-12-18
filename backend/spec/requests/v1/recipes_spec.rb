# frozen_string_literal: true

require "rails_helper"

RSpec.describe "V1::Recipes", type: :request do
  let(:user) { create(:user) }
  let(:headers) { auth_header_for(user) }

  describe "GET /v1/recipes" do
    it "lists only published recipes" do
      create(:recipe, name: "Lentils")
      create(:recipe, :draft, name: "Draft dish")

      get "/v1/recipes", headers: headers

      expect(response).to have_http_status(:ok)
      names = response.parsed_body.map { |r| r["name"] }
      expect(names).to include("Lentils")
      expect(names).not_to include("Draft dish")
    end

    it "exposes the catalog image so plan cards can show it" do
      create(
        :recipe,
        name: "With photo",
        image_url: "https://images.unsplash.com/photo-1?w=1600",
        image_origin: "stock",
        image_credit: "Unsplash"
      )

      get "/v1/recipes", headers: headers

      recipe = response.parsed_body.find { |r| r["name"] == "With photo" }
      expect(recipe["image_url"]).to eq("https://images.unsplash.com/photo-1?w=1600")
    end

    it "filters by tags" do
      create(:recipe, tags: [ "fermented" ], name: "Kimchi")
      create(:recipe, tags: [ "prebiotic" ], name: "Oats")

      get "/v1/recipes", params: { tags: "fermented" }, headers: headers

      names = response.parsed_body.map { |r| r["name"] }
      expect(names).to eq([ "Kimchi" ])
    end

    it "filters by kcal_max" do
      create(:recipe, kcal: 300, name: "Light")
      create(:recipe, kcal: 800, name: "Heavy")

      get "/v1/recipes", params: { kcal_max: 500 }, headers: headers

      names = response.parsed_body.map { |r| r["name"] }
      expect(names).to eq([ "Light" ])
    end
  end

  describe "GET /v1/recipes/:id" do
    it "returns the recipe with its ingredients" do
      recipe = create(:recipe)
      food = create(:food, name: "Lentil")
      create(:recipe_food, recipe: recipe, food: food, quantity_g: 80)

      get "/v1/recipes/#{recipe.id}", headers: headers

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["base_servings"]).to eq(1)
      expect(response.parsed_body["foods"].first["food"]["name"]).to eq("Lentil")
      expect(response.parsed_body["foods"].first["quantity_g"]).to eq(80.0)
    end

    it "includes the instructions (present and nil)" do
      with = create(:recipe, instructions: "Chop\nCook")
      without = create(:recipe, instructions: nil)

      get "/v1/recipes/#{with.id}", headers: headers
      expect(response.parsed_body["instructions"]).to eq("Chop\nCook")

      get "/v1/recipes/#{without.id}", headers: headers
      expect(response.parsed_body).to have_key("instructions")
      expect(response.parsed_body["instructions"]).to be_nil
    end
  end
end
