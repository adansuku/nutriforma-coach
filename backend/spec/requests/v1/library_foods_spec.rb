# frozen_string_literal: true

require "rails_helper"

# NUTRI-045: an organization's food library.
RSpec.describe "V1::LibraryFoods", type: :request do
  let(:organization) { create(:organization) }
  let(:owner) { create(:membership, :owner, organization: organization).user }
  let(:coach) { create(:membership, organization: organization).user }
  let(:path) { "/v1/organizations/#{organization.id}/library/foods" }
  let(:body) do
    { name: "Kéfir", kcal_100g: 60, protein_100g: 3.5, carbs_100g: 4, fat_100g: 3, fiber_100g: 0,
      allergens: %w[lactosa], tags: %w[probiotic], household_unit: "1 vaso" }
  end

  describe "POST" do
    it "creates an own food with the contract fields" do
      post path, params: body.merge(source: "usda"), headers: auth_header_for(coach), as: :json

      expect(response).to have_http_status(:created)
      json = response.parsed_body
      expect(json.keys).to match_array(%w[id name kcal_100g protein_100g carbs_100g fat_100g fiber_100g allergens
                                          tags household_unit status organization_id created_by_id copied_from_id
                                          origin favorite updated_at])
      expect(json).to include("name" => "Kéfir", "allergens" => %w[lactosa], "status" => "draft",
                              "origin" => "organization")
      expect(Food.find(json["id"]).source).to eq("own")
    end

    it "returns 422 for an allergen outside the closed list" do
      post path, params: body.merge(allergens: %w[soja]), headers: auth_header_for(coach), as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to include("Alérgenos")
    end
  end

  describe "PATCH" do
    it "recomputes the organization's recipes using the food when its macros change" do
      food = create(:food, organization: organization, created_by: coach, kcal_100g: 100)
      recipe = create(:recipe, organization: organization)
      create(:recipe_food, recipe: recipe, food: food, quantity_g: 100)

      patch "#{path}/#{food.id}", params: { kcal_100g: 250 }, headers: auth_header_for(coach), as: :json

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["kcal_100g"]).to eq(250.0)
      expect(recipe.reload.kcal).to eq(250)
    end
  end

  describe "DELETE" do
    it "refuses a food used by a recipe (422)" do
      food = create(:food, organization: organization, created_by: coach)
      create(:recipe_food, recipe: create(:recipe, organization: organization), food: food)

      delete "#{path}/#{food.id}", headers: auth_header_for(owner)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to eq(I18n.t("errors.library.in_use"))
      expect(Food.exists?(food.id)).to be(true)
    end
  end

  describe "a global food" do
    it "is listed, filterable, read-only and duplicable" do
      global = create(:food, name: "Huevo", allergens: %w[huevo], tags: %w[protein])
      create(:food, name: "Avena", organization: organization, tags: %w[carbs])

      get path, params: { exclude_allergens: "huevo" }, headers: auth_header_for(coach)
      expect(response.parsed_body.map { |f| f["name"] }).to eq(%w[Avena])

      get path, params: { tags: "protein", origin: "global" }, headers: auth_header_for(coach)
      expect(response.parsed_body.map { |f| f["name"] }).to eq(%w[Huevo])

      patch "#{path}/#{global.id}", params: { name: "Mine" }, headers: auth_header_for(owner), as: :json
      expect(response).to have_http_status(:forbidden)

      post "#{path}/#{global.id}/duplicate", headers: auth_header_for(coach)
      expect(response).to have_http_status(:created)
      expect(response.parsed_body).to include("name" => "Huevo", "status" => "draft", "copied_from_id" => global.id,
                                              "organization_id" => organization.id)
    end
  end
end
