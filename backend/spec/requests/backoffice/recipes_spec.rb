# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Backoffice::Recipes", type: :request do
  let(:admin) { Admin.create!(email: "a@test.com", password: "password123", name: "A", role: "superadmin") }

  before { sign_in admin, scope: :admin }

  describe "GET /admin/recipes" do
    it "renders the gallery" do
      create(:recipe, name: "Lentejas", status: "published")
      get "/admin/recipes"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Lentejas")
      expect(response.body).to include("Recetas")
    end

    it "filters by status" do
      create(:recipe, name: "SoloPublicada", status: "published")
      create(:recipe, :draft, name: "SoloBorrador")
      get "/admin/recipes", params: { filter: "draft" }

      expect(response.body).to include("SoloBorrador")
      expect(response.body).not_to include("SoloPublicada")
    end
  end

  describe "POST /admin/recipes" do
    it "creates a recipe and normalizes comma-separated tags" do
      expect do
        post "/admin/recipes", params: {
          recipe: { name: "Nueva", base_servings: 1, kcal: 350, status: "published",
                    tags: [ "prebiotic, high_fiber" ] }
        }
      end.to change(Recipe, :count).by(1)

      recipe = Recipe.last
      expect(recipe.name).to eq("Nueva")
      expect(recipe.tags).to contain_exactly("prebiotic", "high_fiber")
      expect(response).to redirect_to("/admin/recipes")
    end
  end

  describe "PATCH /admin/recipes/:id" do
    it "updates a recipe" do
      recipe = create(:recipe, status: "draft")
      patch "/admin/recipes/#{recipe.id}", params: { recipe: { status: "published" } }

      expect(recipe.reload.status).to eq("published")
    end
  end

  describe "authentication" do
    it "redirects to sign in when not authenticated" do
      sign_out :admin
      get "/admin/recipes"

      expect(response).to redirect_to("/admin/sign_in")
    end
  end
end
