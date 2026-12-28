# frozen_string_literal: true

module Backoffice
  # Food catalog management.
  class FoodsController < BaseController
    before_action :set_food, only: %i[edit update destroy]

    def index
      @filter = params[:filter]
      @foods = filtered_foods.order(:name)
    end

    def new
      @food = Food.new(status: "draft")
    end

    def edit; end

    def create
      @food = Food.new(food_params)
      if @food.save
        redirect_to backoffice_foods_path, notice: t("backoffice.foods.created")
      else
        render :new, status: :unprocessable_content
      end
    end

    def update
      if @food.update(food_params)
        # NUTRI-045: private library recipes may use this global food.
        Library::RecomputeRecipeMacros.for_food(@food) if @food.saved_change_to_macros?
        redirect_to backoffice_foods_path, notice: t("backoffice.foods.updated")
      else
        render :edit, status: :unprocessable_content
      end
    end

    # An item still used (by a plan, a recipe or a block) is kept: say so.
    def destroy
      if ::Library::DestroyItem.call(@food)
        redirect_to backoffice_foods_path, notice: t("backoffice.foods.destroyed")
      else
        redirect_to backoffice_foods_path, alert: t("backoffice.foods.in_use")
      end
    end

    private

    def set_food
      @food = Food.global.find(params[:id])
    end

    def filtered_foods
      case @filter
      when "published" then Food.global.published
      when "draft" then Food.global.draft
      else Food.global
      end
    end

    def food_params
      permitted = params.require(:food).permit(
        :name, :source, :source_ref, :kcal_100g, :protein_100g, :carbs_100g,
        :fat_100g, :fiber_100g, :household_unit, :status, allergens: [], tags: []
      )
      %i[allergens tags].each do |key|
        next unless permitted[key].is_a?(Array)

        permitted[key] = permitted[key].join(",").split(",").map(&:strip).reject(&:blank?)
      end
      permitted
    end
  end
end
