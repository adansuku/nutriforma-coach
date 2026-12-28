# frozen_string_literal: true

module Backoffice
  # Recipe catalog management — the main screen for the nutrition expert.
  class RecipesController < BaseController
    before_action :set_recipe, only: %i[edit update destroy]

    def index
      @filter = params[:filter]
      @recipes = filtered_recipes.order(created_at: :desc)
    end

    def new
      @recipe = Recipe.new(base_servings: 1, status: "draft")
    end

    def edit; end

    def create
      @recipe = Recipe.new(recipe_params)
      if @recipe.save
        redirect_to backoffice_recipes_path, notice: t("backoffice.recipes.created")
      else
        render :new, status: :unprocessable_content
      end
    end

    def update
      if @recipe.update(recipe_params)
        redirect_to backoffice_recipes_path, notice: t("backoffice.recipes.updated")
      else
        render :edit, status: :unprocessable_content
      end
    end

    # An item still used (by a plan, a recipe or a block) is kept: say so.
    def destroy
      if ::Library::DestroyItem.call(@recipe)
        redirect_to backoffice_recipes_path, notice: t("backoffice.recipes.destroyed")
      else
        redirect_to backoffice_recipes_path, alert: t("backoffice.recipes.in_use")
      end
    end

    private

    def set_recipe
      @recipe = Recipe.global.find(params[:id])
    end

    def filtered_recipes
      case @filter
      when "published" then Recipe.global.published
      when "draft" then Recipe.global.draft
      when "fermented", "high_fiber", "prebiotic" then Recipe.global.where("tags @> ARRAY[?]::varchar[]", [ @filter ])
      else Recipe.global
      end
    end

    def recipe_params
      permitted = params.require(:recipe).permit(
        :name, :base_servings, :instructions, :kcal, :protein, :carbs, :fat,
        :fiber_g, :image_url, :image_origin, :image_credit, :status, tags: []
      )
      # Tags come from the checkboxes (plus the hidden blank that lets unticking
      # all of them clear the column); a comma-separated entry is still split.
      # Blanks are dropped either way.
      if permitted[:tags].is_a?(Array)
        permitted[:tags] = permitted[:tags].join(",").split(",").map(&:strip).reject(&:blank?)
      end
      permitted
    end
  end
end
