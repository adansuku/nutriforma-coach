# frozen_string_literal: true

require "rails_helper"

# NUTRI-045: an organization's recipe library.
RSpec.describe "V1::LibraryRecipes", type: :request do
  let(:organization) { create(:organization) }
  let(:owner) { member("owner") }
  let(:coach) { member("coach") }
  let(:assistant) { member("assistant") }
  let(:path) { "/v1/organizations/#{organization.id}/library/recipes" }
  let(:oats) { create(:food, name: "Avena", kcal_100g: 380, protein_100g: 13, carbs_100g: 60, fat_100g: 7, fiber_100g: 10) }
  let(:milk) do
    create(:food, name: "Leche", organization: organization, kcal_100g: 46, protein_100g: 3.4, carbs_100g: 4.8,
                  fat_100g: 1.6, fiber_100g: 0, allergens: %w[lactosa])
  end

  def member(role, org = organization)
    create(:membership, organization: org, role: role).user
  end

  def recipe_body(**overrides)
    { name: "Porridge", base_servings: 2, instructions: "Cook", tags: %w[breakfast],
      foods: [ { food_id: oats.id, quantity_g: 50, note: "fine" }, { food_id: milk.id, quantity_g: 200 } ] }
      .merge(overrides)
  end

  describe "ACCEPTANCE: a coach's private recipe stays inside their organization" do
    it "computes macros from foods, is 404 / absent for another organization and never reaches a solo athlete" do
      post path, params: recipe_body(status: "published", kcal: 9999), headers: auth_header_for(coach), as: :json

      expect(response).to have_http_status(:created)
      body = response.parsed_body
      # oats 190 kcal + milk 92 kcal = 282 / 2 servings; client kcal ignored
      expect(body).to include("kcal" => 141, "protein" => 6.7, "carbs" => 19.8, "fat" => 3.4, "fiber_g" => 2.5,
                              "status" => "published", "origin" => "organization",
                              "organization_id" => organization.id, "created_by_id" => coach.id,
                              "allergens" => %w[lactosa], "favorite" => false)
      recipe_id = body["id"]

      other_org = create(:organization)
      other_coach = member("coach", other_org)
      other_path = "/v1/organizations/#{other_org.id}/library/recipes"

      get "#{other_path}/#{recipe_id}", headers: auth_header_for(other_coach)
      expect(response).to have_http_status(:not_found)

      get other_path, headers: auth_header_for(other_coach)
      expect(response.parsed_body.map { |r| r["id"] }).not_to include(recipe_id)

      # Through organization A's URL, a non-member is 404 as well.
      get "#{path}/#{recipe_id}", headers: auth_header_for(other_coach)
      expect(response).to have_http_status(:not_found)

      # The solo-athlete generator never plans it (also covered against the
      # full seed in spec/services/library_isolation_generators_spec.rb).
      create(:recipe, name: "Global meal")
      plan = GenerateNutritionPlan.new(create(:profile).user).call
      expect(plan.meals.map(&:recipe_id)).not_to include(recipe_id)
    end
  end

  describe "POST" do
    it "returns the detail with ingredients and the contract fields" do
      post path, params: recipe_body, headers: auth_header_for(coach), as: :json

      expect(response).to have_http_status(:created)
      body = response.parsed_body
      expect(body.keys).to match_array(%w[id name base_servings instructions kcal protein carbs fat fiber_g tags
                                          image_url image_origin image_credit status organization_id created_by_id
                                          copied_from_id origin favorite updated_at allergens foods])
      expect(body["status"]).to eq("draft")
      expect(body["foods"]).to contain_exactly(
        a_hash_including("food" => a_hash_including("id" => oats.id, "name" => "Avena"), "quantity_g" => 50.0,
                         "note" => "fine"),
        a_hash_including("food" => a_hash_including("id" => milk.id), "quantity_g" => 200.0, "note" => nil)
      )
    end

    it "accepts a wrapped body too" do
      post path, params: { item: recipe_body(name: "Wrapped") }, headers: auth_header_for(coach), as: :json

      expect(response.parsed_body["name"]).to eq("Wrapped")
    end

    it "returns 422 for another organization's food and creates nothing" do
      foreign = create(:food, organization: create(:organization))

      expect do
        post path, params: recipe_body(foods: [ { food_id: foreign.id, quantity_g: 10 } ]),
                   headers: auth_header_for(coach), as: :json
      end.not_to change(Recipe, :count)
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to include("Los alimentos")
    end

    it "returns 422 for a malformed foods list" do
      post path, params: recipe_body(foods: "oats"), headers: auth_header_for(coach), as: :json

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "returns 422 for a missing name" do
      post path, params: recipe_body(name: ""), headers: auth_header_for(coach), as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to include("El nombre")
    end

    it "lets an assistant create a draft but not a published recipe" do
      post path, params: recipe_body, headers: auth_header_for(assistant), as: :json
      expect(response).to have_http_status(:created)

      post path, params: recipe_body(status: "published"), headers: auth_header_for(assistant), as: :json
      expect(response).to have_http_status(:forbidden)
      expect(response.parsed_body["error"]).to eq(I18n.t("errors.not_authorized"))
    end

    it "returns 404 for an organization the user isn't a member of" do
      post "/v1/organizations/#{create(:organization).id}/library/recipes", params: recipe_body,
                                                                           headers: auth_header_for(coach), as: :json

      expect(response).to have_http_status(:not_found)
    end

    it "requires authentication" do
      post path, params: recipe_body, as: :json

      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "PATCH" do
    let(:recipe) do
      post path, params: recipe_body, headers: auth_header_for(coach), as: :json
      Recipe.find(response.parsed_body["id"])
    end

    it "replaces ingredients and recomputes macros" do
      patch "#{path}/#{recipe.id}", params: { foods: [ { food_id: milk.id, quantity_g: 100 } ], base_servings: 1 },
                                    headers: auth_header_for(coach), as: :json

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to include("kcal" => 46, "base_servings" => 1)
      expect(response.parsed_body["foods"].size).to eq(1)
    end

    it "keeps ingredients when `foods` is absent" do
      patch "#{path}/#{recipe.id}", params: { name: "Renamed" }, headers: auth_header_for(coach), as: :json

      expect(response.parsed_body).to include("name" => "Renamed", "kcal" => 141)
      expect(response.parsed_body["foods"].size).to eq(2)
    end

    it "lets the creator publish but not a colleague coach" do
      colleague = member("coach")

      patch "#{path}/#{recipe.id}", params: { status: "published" }, headers: auth_header_for(colleague), as: :json
      expect(response).to have_http_status(:forbidden)

      patch "#{path}/#{recipe.id}", params: { status: "published" }, headers: auth_header_for(coach), as: :json
      expect(response.parsed_body["status"]).to eq("published")
    end

    it "lets an assistant edit a draft but not a published recipe" do
      patch "#{path}/#{recipe.id}", params: { name: "By assistant" }, headers: auth_header_for(assistant), as: :json
      expect(response).to have_http_status(:ok)

      recipe.update!(status: "published")
      patch "#{path}/#{recipe.id}", params: { name: "Again" }, headers: auth_header_for(assistant), as: :json
      expect(response).to have_http_status(:forbidden)
    end
  end

  describe "a global recipe" do
    let!(:global) { create(:recipe, name: "Global bowl", kcal: 400) }

    it "is listed when published, with origin global; a global draft is not" do
      create(:recipe, :draft, name: "Global draft")

      get path, headers: auth_header_for(assistant)

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.map { |r| r["name"] }).to eq([ "Global bowl" ])
      expect(response.parsed_body.first).to include("origin" => "global", "organization_id" => nil)
      expect(response.parsed_body.first).not_to have_key("foods")
    end

    it "is read-only: PATCH and DELETE are 403 with a specific message" do
      patch "#{path}/#{global.id}", params: { name: "Mine" }, headers: auth_header_for(owner), as: :json
      expect(response).to have_http_status(:forbidden)
      expect(response.parsed_body["error"]).to eq(I18n.t("errors.library.global_read_only"))

      delete "#{path}/#{global.id}", headers: auth_header_for(owner)
      expect(response).to have_http_status(:forbidden)
      expect(global.reload.name).to eq("Global bowl")
    end

    it "is duplicated into the organization as a draft with its ingredients" do
      create(:recipe_food, recipe: global, food: oats, quantity_g: 100)

      post "#{path}/#{global.id}/duplicate", headers: auth_header_for(assistant)

      expect(response).to have_http_status(:created)
      expect(response.parsed_body).to include("name" => "Global bowl", "status" => "draft", "origin" => "organization",
                                              "copied_from_id" => global.id, "created_by_id" => assistant.id,
                                              "kcal" => 380)
      expect(response.parsed_body["foods"].map { |f| f["food"]["id"] }).to eq([ oats.id ])
    end

    it "is 404 when it is a draft" do
      draft = create(:recipe, :draft)

      get "#{path}/#{draft.id}", headers: auth_header_for(owner)
      expect(response).to have_http_status(:not_found)

      post "#{path}/#{draft.id}/duplicate", headers: auth_header_for(owner)
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "DELETE" do
    it "deletes the creator's recipe (204) but refuses one used in a plan (422)" do
      recipe = create(:recipe, organization: organization, created_by: coach)
      used = create(:recipe, organization: organization, created_by: coach)
      meal = create(:meal, recipe: used)

      delete "#{path}/#{recipe.id}", headers: auth_header_for(coach)
      expect(response).to have_http_status(:no_content)
      expect(Recipe.exists?(recipe.id)).to be(false)

      delete "#{path}/#{used.id}", headers: auth_header_for(coach)
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to eq(I18n.t("errors.library.in_use"))
      expect(Meal.exists?(meal.id)).to be(true)
    end

    # NUTRI-047: a recipe used by a nutrition block is kept.
    it "refuses a recipe used in a nutrition block (422) and keeps the block's row" do
      used = create(:recipe, organization: organization, created_by: coach)
      row = create(:block_recipe, block: create(:block, :meal, organization: organization), recipe: used, meal_type: nil)

      delete "#{path}/#{used.id}", headers: auth_header_for(coach)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]).to eq(I18n.t("errors.library.in_use"))
      expect(Recipe.exists?(used.id)).to be(true)
      expect(BlockRecipe.exists?(row.id)).to be(true)
    end

    it "is 403 for a colleague's recipe and for an assistant" do
      recipe = create(:recipe, organization: organization, created_by: owner)

      [ coach, assistant ].each do |user|
        delete "#{path}/#{recipe.id}", headers: auth_header_for(user)
        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  describe "GET with filters" do
    it "filters by tags, allergens and macros, and marks favorites per user" do
      own = create(:recipe, name: "Own", organization: organization, tags: %w[snack], kcal: 150)
      create(:recipe_food, recipe: own, food: milk)
      create(:recipe, name: "Global", tags: %w[snack], kcal: 600)
      create(:library_favorite, user: coach, item: own)

      get path, params: { tags: "snack", exclude_allergens: "lactosa" }, headers: auth_header_for(coach)
      expect(response.parsed_body.map { |r| r["name"] }).to eq(%w[Global])

      get path, params: { kcal_max: 200 }, headers: auth_header_for(coach)
      expect(response.parsed_body.map { |r| [ r["name"], r["favorite"], r["allergens"] ] })
        .to eq([ [ "Own", true, %w[lactosa] ] ])

      get path, params: { favorites: "true" }, headers: auth_header_for(owner)
      expect(response.parsed_body).to be_empty
    end

    # NUTRI-052: franja filter.
    it "filters by meal type, keeping recipes without any meal tag" do
      create(:recipe, name: "Porridge", tags: %w[breakfast])
      create(:recipe, name: "Stew", tags: %w[lunch], organization: organization)
      create(:recipe, name: "Salad", tags: %w[vegan])

      get path, params: { meal_type: "lunch" }, headers: auth_header_for(coach)
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.map { |r| r["name"] }).to eq(%w[Salad Stew])

      get path, params: { meal_type: "elevenses" }, headers: auth_header_for(coach)
      expect(response.parsed_body).to be_empty
    end
  end
end
