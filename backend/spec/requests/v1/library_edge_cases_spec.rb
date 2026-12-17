# frozen_string_literal: true

require "rails_helper"

# NUTRI-045: edge cases of the organization library API not pinned by the
# per-kind request specs (ownership after an author leaves, mass assignment,
# invalid input, cross-organization isolation of duplicates and favorites,
# filter robustness and query count).
RSpec.describe "V1 library edge cases", type: :request do
  let(:organization) { create(:organization) }
  let(:owner) { member("owner") }
  let(:coach) { member("coach") }
  let(:assistant) { member("assistant") }
  let(:path) { "/v1/organizations/#{organization.id}/library/recipes" }
  let(:global_food) { create(:food, kcal_100g: 200, protein_100g: 10, carbs_100g: 20, fat_100g: 5, fiber_100g: 2) }

  def member(role, org = organization)
    create(:membership, organization: org, role: role).user
  end

  def private_recipe(**attributes)
    create(:recipe, :draft, organization: organization, created_by: coach, **attributes).tap do |recipe|
      create(:recipe_food, recipe: recipe, food: global_food, quantity_g: 100)
      Library::RecomputeRecipeMacros.for_recipe(recipe)
    end
  end

  describe "an item whose creator's account was deleted" do
    let!(:recipe) { private_recipe(name: "Orphan") }
    let!(:other_coach) { member("coach") }

    before { coach.destroy! }

    it "keeps the item with created_by nullified" do
      expect(recipe.reload.created_by_id).to be_nil
    end

    it "is still editable by any coach and an assistant (draft), but only the owner publishes or deletes it" do
      patch "#{path}/#{recipe.id}", params: { name: "Renamed" }, headers: auth_header_for(other_coach), as: :json
      expect(response).to have_http_status(:ok)

      patch "#{path}/#{recipe.id}", params: { name: "Again" }, headers: auth_header_for(assistant), as: :json
      expect(response).to have_http_status(:ok)

      patch "#{path}/#{recipe.id}", params: { status: "published" }, headers: auth_header_for(other_coach), as: :json
      expect(response).to have_http_status(:forbidden)

      delete "#{path}/#{recipe.id}", headers: auth_header_for(other_coach)
      expect(response).to have_http_status(:forbidden)

      patch "#{path}/#{recipe.id}", params: { status: "published" }, headers: auth_header_for(owner), as: :json
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to include("status" => "published", "created_by_id" => nil)

      delete "#{path}/#{recipe.id}", headers: auth_header_for(owner)
      expect(response).to have_http_status(:no_content)
      expect(Recipe.exists?(recipe.id)).to be(false)
    end
  end

  describe "mass assignment" do
    let(:other_org) { create(:organization) }
    let(:other_user) { create(:user, :coach) }

    it "PATCH never moves an item, changes its author, its source pointer or its computed macros" do
      recipe = private_recipe(name: "Mine")
      macros = recipe.reload.slice(:kcal, :protein, :carbs, :fat, :fiber_g)
      forged = { organization_id: other_org.id, created_by_id: other_user.id, copied_from_id: SecureRandom.uuid,
                 ai_origin: { model: "x" }, kcal: 9999, protein: 999, image_origin: "ai" }

      patch "#{path}/#{recipe.id}", params: forged.merge(name: "Still mine"), headers: auth_header_for(coach), as: :json
      expect(response).to have_http_status(:ok)

      # Wrapped body too.
      patch "#{path}/#{recipe.id}", params: { item: forged }, headers: auth_header_for(coach), as: :json
      expect(response).to have_http_status(:ok)

      expect(recipe.reload).to have_attributes(name: "Still mine", organization_id: organization.id,
                                               created_by_id: coach.id, copied_from_id: nil, ai_origin: nil,
                                               image_origin: nil, **macros)
    end

    it "a food's source stays 'own' on PATCH" do
      food = create(:food, source: "own", organization: organization, created_by: coach)

      patch "/v1/organizations/#{organization.id}/library/foods/#{food.id}",
            params: { source: "usda", organization_id: other_org.id }, headers: auth_header_for(coach), as: :json

      expect(response).to have_http_status(:ok)
      expect(food.reload).to have_attributes(source: "own", organization_id: organization.id)
    end

    it "POST with a forged created_by_id still records the requesting user" do
      post path, params: { name: "Forged", base_servings: 1, created_by_id: owner.id, copied_from_id: SecureRandom.uuid },
                 headers: auth_header_for(assistant), as: :json

      expect(response).to have_http_status(:created)
      expect(Recipe.find(response.parsed_body["id"])).to have_attributes(created_by_id: assistant.id, copied_from_id: nil)
    end
  end

  describe "status values outside Catalogable::STATUSES" do
    it "POST: 422 for a coach (nothing saved), 403 for an assistant" do
      expect do
        post path, params: { name: "Weird", base_servings: 1, status: "archived" }, headers: auth_header_for(coach), as: :json
      end.not_to change(Recipe, :count)
      expect(response).to have_http_status(:unprocessable_content)

      post path, params: { name: "Weird", base_servings: 1, status: "archived" }, headers: auth_header_for(assistant),
                 as: :json
      expect(response).to have_http_status(:forbidden)
    end

    it "PATCH: an assistant can't smuggle a non-draft status onto a draft" do
      recipe = private_recipe

      [ "archived", "", "Draft", "published " ].each do |status|
        patch "#{path}/#{recipe.id}", params: { status: status }, headers: auth_header_for(assistant), as: :json
        expect(response).to have_http_status(:forbidden), "status #{status.inspect} → #{response.status}"
      end
      expect(recipe.reload.status).to eq("draft")
    end
  end

  describe "ingredients" do
    it "PATCH with another organization's food is 422 and keeps the previous ingredients and macros" do
      recipe = private_recipe
      before = recipe.reload.slice(:kcal, :protein, :carbs, :fat, :fiber_g)
      foreign = create(:food, organization: create(:organization))

      patch "#{path}/#{recipe.id}", params: { name: "Changed", foods: [ { food_id: foreign.id, quantity_g: 10 } ] },
                                    headers: auth_header_for(coach), as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(recipe.reload).to have_attributes(name: recipe.name, **before)
      expect(recipe.recipe_foods.map(&:food_id)).to eq([ global_food.id ])
    end

    it "is 422 (not 500) for a food_id that isn't a uuid" do
      post path, params: { name: "Bad id", base_servings: 1, foods: [ { food_id: "not-a-uuid", quantity_g: 10 } ] },
                 headers: auth_header_for(coach), as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(Recipe.where(name: "Bad id")).not_to exist
    end

    it "is 422 for a food_id given as an object or a list" do
      [ { id: global_food.id }, [ global_food.id ] ].each do |food_id|
        post path, params: { name: "Odd", base_servings: 1, foods: [ { food_id: food_id, quantity_g: 10 } ] },
                   headers: auth_header_for(coach), as: :json

        expect(response).to have_http_status(:unprocessable_content), "food_id #{food_id.inspect} → #{response.status}"
      end
      expect(Recipe.where(name: "Odd")).not_to exist
    end
  end

  describe "duplicate" do
    it "is 404 for another organization's item and creates nothing" do
      foreign = create(:recipe, organization: create(:organization))

      expect do
        post "#{path}/#{foreign.id}/duplicate", headers: auth_header_for(owner)
      end.not_to change(Recipe, :count)
      expect(response).to have_http_status(:not_found)
    end

    it "copies an own item as a new draft of the requesting user, leaving the source untouched" do
      source = private_recipe(name: "Base").tap { |r| r.update!(status: "published") }

      post "#{path}/#{source.id}/duplicate", headers: auth_header_for(assistant)

      expect(response).to have_http_status(:created)
      expect(response.parsed_body).to include("name" => "Base", "status" => "draft", "copied_from_id" => source.id,
                                              "created_by_id" => assistant.id, "kcal" => source.reload.kcal)
      expect(source.reload).to have_attributes(status: "published", created_by_id: coach.id)
    end
  end

  describe "favorites across organizations" do
    let(:other_org) { create(:organization) }
    let(:both) { member("coach").tap { |user| create(:membership, organization: other_org, user: user) } }

    it "a favorite of a private item never shows up in another organization's library" do
      recipe = private_recipe(name: "Org A only")
      put "#{path}/#{recipe.id}/favorite", headers: auth_header_for(both)
      expect(response).to have_http_status(:ok)

      get "/v1/organizations/#{other_org.id}/library/recipes", params: { favorites: "true" }, headers: auth_header_for(both)
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to be_empty

      get "/v1/organizations/#{other_org.id}/library/recipes/#{recipe.id}", headers: auth_header_for(both)
      expect(response).to have_http_status(:not_found)

      get path, params: { favorites: "true" }, headers: auth_header_for(both)
      expect(response.parsed_body.map { |r| r["id"] }).to eq([ recipe.id ])
    end

    it "a global favorite is the user's in every organization and nobody else's" do
      global = create(:recipe, name: "Global favorite")
      other_member = member("coach", other_org)
      put "#{path}/#{global.id}/favorite", headers: auth_header_for(both)

      get "/v1/organizations/#{other_org.id}/library/recipes", params: { favorites: "true" }, headers: auth_header_for(both)
      expect(response.parsed_body.map { |r| [ r["id"], r["favorite"] ] }).to eq([ [ global.id, true ] ])

      get "/v1/organizations/#{other_org.id}/library/recipes", headers: auth_header_for(other_member)
      expect(response.parsed_body.find { |r| r["id"] == global.id }["favorite"]).to be(false)
    end

    it "a favorite on a global item that is later unpublished drops out of the list" do
      global = create(:recipe, name: "Retired")
      create(:library_favorite, user: coach, item: global)
      global.update!(status: "draft")

      get path, params: { favorites: "true" }, headers: auth_header_for(coach)
      expect(response.parsed_body).to be_empty

      put "#{path}/#{global.id}/favorite", headers: auth_header_for(coach)
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "filters" do
    before do
      private_recipe(name: "Own 100%")
      create(:recipe, name: "Global")
    end

    def names(params)
      get path, params: params, headers: auth_header_for(coach)
      expect(response).to have_http_status(:ok)
      response.parsed_body.map { |r| r["name"] }
    end

    it "matches nothing for an unknown status or origin" do
      expect(names(status: "archived")).to be_empty
      expect(names(origin: "elsewhere")).to be_empty
    end

    it "treats LIKE wildcards in q literally" do
      expect(names(q: "%")).to eq([ "Own 100%" ])
      expect(names(q: "_")).to be_empty
    end

    it "ignores non-numeric and non-finite macro bounds instead of failing" do
      %w[abc NaN Infinity -Infinity 1e999].each do |value|
        get path, params: { kcal_min: value, protein_max: value }, headers: auth_header_for(coach)
        expect(response).to have_http_status(:ok), "#{value} → #{response.status}"
      end
    end

    it "combines origin with status (a global draft never appears)" do
      create(:recipe, :draft, name: "Global draft")

      expect(names(origin: "global", status: "draft")).to be_empty
      expect(names(origin: "organization", status: "draft")).to eq([ "Own 100%" ])
    end
  end

  describe "index query count" do
    def library_queries
      queries = []
      callback = lambda do |*, payload|
        queries << payload[:sql] unless payload[:name] == "SCHEMA" || payload[:sql].match?(/\A\s*(BEGIN|COMMIT|SAVEPOINT|RELEASE)/)
      end
      ActiveSupport::Notifications.subscribed(callback, "sql.active_record") do
        get path, headers: auth_header_for(coach)
      end
      expect(response).to have_http_status(:ok)
      queries.size
    end

    it "does not grow with the number of recipes (no N+1 on allergens or favorites)" do
      private_recipe
      coach
      baseline = library_queries

      4.times do
        recipe = private_recipe
        create(:recipe_food, recipe: recipe, food: create(:food, allergens: %w[gluten]))
        create(:library_favorite, user: coach, item: recipe)
      end

      expect(library_queries).to eq(baseline)
    end
  end
end
