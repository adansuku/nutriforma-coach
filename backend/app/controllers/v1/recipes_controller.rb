# frozen_string_literal: true

module V1
  # Read-only recipe catalog. Only published records are exposed.
  # GET /v1/recipes · GET /v1/recipes/:id
  class RecipesController < BaseController
    def index
      recipes = RecipesQuery.new.call(filter_params)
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
  end
end
