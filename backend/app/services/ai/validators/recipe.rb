# frozen_string_literal: true

module Ai
  module Validators
    # One AI recipe (NUTRI-055): name 1–120, base_servings 1–12, instructions
    # present and ≤ 4000, 1–15 ingredients whose `food_id` is a candidate food
    # and `quantity_g` 1–1000, no ingredient carrying a forbidden allergen and
    # no red line. `foods` maps each candidate food id to its allergens; `tags`
    # are set by the backend (diet + meal slot), never by the model.
    class Recipe
      SERVINGS_RANGE = (1..12)
      INGREDIENTS_RANGE = (1..15)
      QUANTITY_RANGE = (1..1000)
      INSTRUCTIONS_MAX = 4000

      def initialize(foods:, forbidden_allergens:, tags:)
        @foods = foods
        @forbidden = forbidden_allergens
        @tags = tags
      end

      def call(item)
        return Outcome.new(attributes: {}, ingredients: nil, reasons: [ "invalid_item" ]) unless item.is_a?(Hash)

        attributes = { name: Validators.text(item["name"]), base_servings: item["base_servings"],
                       instructions: Validators.text(item["instructions"]), tags: @tags }
        ingredients = ingredients_of(item)
        Outcome.new(attributes: attributes, ingredients: ingredients,
                    reasons: (recipe_reasons(attributes) + ingredient_reasons(item, ingredients)).uniq)
      end

      private

      def ingredients_of(item)
        Array(item["ingredients"]).select { |row| row.is_a?(Hash) }.map do |row|
          { food_id: row["food_id"].to_s.downcase, quantity_g: row["quantity_g"] }
        end
      end

      def recipe_reasons(attributes)
        reasons = []
        reasons << "invalid_name" unless Validators.name_ok?(attributes[:name])
        reasons << "invalid_servings" unless Validators.integer_in?(attributes[:base_servings], SERVINGS_RANGE)
        instructions = attributes[:instructions]
        reasons << "invalid_instructions" if instructions.blank? || instructions.length > INSTRUCTIONS_MAX
        reasons << "red_line" if RedLines.violates?(attributes[:name], instructions)
        reasons
      end

      def ingredient_reasons(item, ingredients)
        rows = item["ingredients"]
        return [ "invalid_ingredient_count" ] unless rows.is_a?(Array) && INGREDIENTS_RANGE.cover?(rows.size)

        reasons = []
        reasons << "invalid_ingredient_count" if ingredients.size != rows.size
        reasons << "unknown_food" unless ingredients.all? { |row| @foods.key?(row[:food_id]) }
        reasons << "invalid_quantity" unless ingredients.all? { |row| quantity_ok?(row[:quantity_g]) }
        reasons << "allergen" if ingredients.any? { |row| (Array(@foods[row[:food_id]]) & @forbidden).any? }
        reasons
      end

      def quantity_ok?(value)
        value.is_a?(Numeric) && value >= QUANTITY_RANGE.min && value <= QUANTITY_RANGE.max
      end
    end
  end
end
