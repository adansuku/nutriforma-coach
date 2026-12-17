# frozen_string_literal: true

module Nutrition
  # Per-serving macros of a recipe computed from its ingredients (NUTRI-045).
  # Pure Ruby: each ingredient is a Hash with the food's per-100 g values
  # (`kcal_100g`, `protein_100g`, `carbs_100g`, `fat_100g`, `fiber_100g`)
  # and `quantity_g`. Missing values (nil) count as 0, so an ingredient
  # without a quantity adds nothing.
  #
  #   Σ(value_100g × quantity_g / 100) / base_servings
  #
  # kcal is rounded to an integer; grams to one decimal.
  class RecipeMacros
    Result = Data.define(:kcal, :protein, :carbs, :fat, :fiber_g)

    # Result attribute => ingredient key holding its per-100 g value.
    SOURCES = {
      kcal: :kcal_100g, protein: :protein_100g, carbs: :carbs_100g,
      fat: :fat_100g, fiber_g: :fiber_100g
    }.freeze

    def initialize(base_servings:, ingredients:)
      raise ArgumentError, "base_servings must be positive" unless base_servings.to_f.positive?

      @base_servings = base_servings.to_f
      @ingredients = Array(ingredients)
    end

    def call
      per_serving = SOURCES.to_h { |attr, key| [ attr, total(key) / @base_servings ] }
      Result.new(
        kcal: per_serving[:kcal].round,
        **per_serving.except(:kcal).transform_values { |grams| grams.round(1) }
      )
    end

    private

    def total(key)
      @ingredients.sum { |ingredient| ingredient[key].to_f * ingredient[:quantity_g].to_f / 100.0 }
    end
  end
end
