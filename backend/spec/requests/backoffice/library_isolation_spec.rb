# frozen_string_literal: true

require "rails_helper"

# NUTRI-045 (regression): the backoffice manages the global catalog only;
# organizations' private library items are not staff content.
RSpec.describe "Private library isolation in the backoffice", type: :request do
  let(:admin) { Admin.create!(email: "a@test.com", password: "password123", name: "A", role: "superadmin") }
  let(:organization) { create(:organization) }

  before { sign_in admin, scope: :admin }

  { recipe: "recipes", exercise: "exercises", food: "foods" }.each do |factory, path|
    describe "/admin/#{path}" do
      it "lists global items only, in every filter" do
        create(factory, name: "Global zeta")
        create(factory, name: "Private zeta", organization: organization)

        [ nil, "published" ].each do |filter|
          get "/admin/#{path}", params: { filter: filter }

          expect(response.body).to include("Global zeta")
          expect(response.body).not_to include("Private zeta")
        end
      end

      it "does not open, update or delete a private item" do
        item = create(factory, name: "Private zeta", organization: organization)

        get "/admin/#{path}/#{item.id}/edit"
        expect(response).to have_http_status(:not_found)

        patch "/admin/#{path}/#{item.id}", params: { factory => { name: "Hijacked" } }
        expect(response).to have_http_status(:not_found)

        delete "/admin/#{path}/#{item.id}"
        expect(response).to have_http_status(:not_found)

        expect(item.reload.name).to eq("Private zeta")
      end
    end
  end

  it "keeps private items out of the dashboard counts" do
    create(:recipe)
    create_list(:recipe, 3, organization: organization)

    get "/admin"

    expect(response).to have_http_status(:ok)
    expect(controller.instance_variable_get(:@stats)).to include(recipes: 1, recipes_published: 1)
  end

  it "keeps private AI drafts out of the review queue" do
    create(:recipe, :draft, name: "Private AI draft", organization: organization, ai_origin: { "model" => "x" })

    get "/admin/ai_review"

    expect(response.body).not_to include("Private AI draft")
  end

  it "recomputes private recipes when staff change a global food's macros" do
    food = create(:food, kcal_100g: 100)
    recipe = create(:recipe, organization: organization, kcal: 999)
    create(:recipe_food, recipe: recipe, food: food, quantity_g: 200)

    patch "/admin/foods/#{food.id}", params: { food: { kcal_100g: 150 } }

    expect(recipe.reload.kcal).to eq(300)
  end
end
