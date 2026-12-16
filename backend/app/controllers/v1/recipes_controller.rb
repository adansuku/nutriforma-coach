# frozen_string_literal: true

module V1
  # Read-only recipe catalog. Only published records are exposed.
  # GET /v1/recipes · GET /v1/recipes/:id
  class RecipesController < BaseController
    def index
      # NUTRI-022: when the authenticated user has a profile with declared
      # diet/allergies, the catalog they see already excludes what's
      # forbidden for them — so "Cambiar" never offers a prohibited
      # alternative. No profile or no restrictions: unchanged behavior.
      recipes = RecipesQuery.new(Recipe.published.with_allergens).call(filter_params)
      recipes = recipes.select { |r| recipe_filter.eligible?(r) } if restricted?
      render json: recipes.map { |r| RecipeSerializer.list(r) }, status: :ok
    end

    def show
      recipe = Recipe.published.find(params[:id])
      render json: RecipeSerializer.detail(recipe), status: :ok
    end

    private

    def filter_params
      params.permit(:tags, :kcal_max)
    end

    def restricted?
      current_user.profile && (current_user.profile.diet_prefs.present? || current_user.profile.allergies.present?)
    end

    def recipe_filter
      Rules::RecipeFilter.new(diet_prefs: current_user.profile.diet_prefs, allergies: current_user.profile.allergies)
    end
  end
end
