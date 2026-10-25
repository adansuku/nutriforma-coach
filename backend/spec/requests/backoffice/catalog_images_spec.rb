# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Backoffice catalog images", type: :request do
  let(:admin) { Admin.create!(email: "images@test.com", password: "password123", name: "A", role: "superadmin") }

  before { sign_in admin, scope: :admin }

  describe "recipes" do
    it "shows the placeholder when the recipe has no photo" do
      recipe = create(:recipe, name: "SinFoto", status: "published", image_url: nil)

      get "/admin/recipes/#{recipe.id}/edit"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Origen de la imagen")
      expect(response.body).to include("/images/catalog-placeholder.svg")
    end

    it "shows the photo and its credit" do
      recipe = create(
        :recipe,
        name: "ConFoto",
        image_url: "https://images.unsplash.com/photo-123?w=600",
        image_origin: "stock",
        image_credit: "Unsplash"
      )

      get "/admin/recipes/#{recipe.id}/edit"

      expect(response.body).to include("https://images.unsplash.com/photo-123?w=600")
      expect(response.body).to include("Unsplash")
    end

    it "saves origin and credit" do
      recipe = create(:recipe, name: "Buena")

      patch "/admin/recipes/#{recipe.id}", params: {
        recipe: { image_url: "https://cdn.test/a.jpg", image_origin: "own", image_credit: "Nutriforma" }
      }

      expect(response).to have_http_status(:redirect)
      expect(recipe.reload.image_source).to eq("own")
      expect(recipe.image_credit).to eq("Nutriforma")
    end

    it "rejects a non-https URL and does not save it" do
      recipe = create(:recipe, name: "Mala")

      patch "/admin/recipes/#{recipe.id}", params: {
        recipe: { image_url: "http://example.test/a.jpg", image_origin: "own" }
      }

      expect(response).to have_http_status(422)
      expect(response.body).to include("debe ser una URL https válida")
      expect(recipe.reload.image_url).to be_nil
    end

    it "rejects a photo without origin" do
      recipe = create(:recipe, name: "SinOrigen")

      patch "/admin/recipes/#{recipe.id}", params: {
        recipe: { image_url: "https://cdn.test/a.jpg", image_origin: "" }
      }

      expect(response).to have_http_status(422)
      expect(recipe.reload.image_url).to be_nil
    end

    it "creates a recipe without any image" do
      expect do
        post "/admin/recipes", params: {
          recipe: { name: "SinFotoNueva", base_servings: 1, status: "published", image_origin: "" }
        }
      end.to change(Recipe, :count).by(1)

      recipe = Recipe.last
      expect(recipe.image_url).to be_nil
      expect(recipe.image_origin).to be_nil
      expect(recipe.image_source).to eq("placeholder")
    end

    it "clears the origin and credit when the URL is removed" do
      recipe = create(
        :recipe,
        name: "SeQuedaSinFoto",
        image_url: "https://cdn.test/a.jpg",
        image_origin: "own",
        image_credit: "Nutriforma"
      )

      patch "/admin/recipes/#{recipe.id}", params: {
        recipe: { image_url: "", image_origin: "own", image_credit: "Nutriforma" }
      }

      expect(response).to have_http_status(:redirect)
      recipe.reload
      expect(recipe.image_url).to be_nil
      expect(recipe.image_origin).to be_nil
      expect(recipe.image_credit).to be_nil
    end
  end

  describe "exercises" do
    it "shows the placeholder and saves the origin" do
      exercise = create(:exercise, name: "Sentadilla", image_url: nil)

      get "/admin/exercises/#{exercise.id}/edit"
      expect(response.body).to include("/images/catalog-placeholder.svg")

      patch "/admin/exercises/#{exercise.id}", params: {
        exercise: { image_url: "https://cdn.test/sentadilla.jpg", image_origin: "own", image_credit: "Nutriforma" }
      }

      expect(response).to have_http_status(:redirect)
      expect(exercise.reload.image_source).to eq("own")
    end

    it "creates an exercise without any image" do
      expect do
        post "/admin/exercises", params: {
          exercise: { name: "SinFotoNuevo", type: "strength", status: "published", image_origin: "" }
        }
      end.to change(Exercise, :count).by(1)

      expect(Exercise.last.image_source).to eq("placeholder")
    end

    it "rejects a non-https URL" do
      exercise = create(:exercise, name: "Remo")

      patch "/admin/exercises/#{exercise.id}", params: {
        exercise: { image_url: "http://example.test/remo.jpg", image_origin: "own" }
      }

      expect(response).to have_http_status(422)
      expect(exercise.reload.image_url).to be_nil
    end
  end
end
