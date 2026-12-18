# frozen_string_literal: true

module Ai
  module Prompts
    # Prompt + schema to generate `brief.count` recipes (NUTRI-055) made only
    # of the candidate foods (Ai::CandidateFoods), listed as
    # `id | name | allergens | kcal/100g`. The model answers food ids and
    # grams; macros are computed by the backend, tags set by it.
    class Recipes
      def initialize(brief, foods:)
        @brief = brief
        @foods = foods
      end

      def request(model:)
        Request.new(task: :recipes, system: system, prompt: prompt, schema: schema, model: model,
                    context: { brief: @brief.to_h, foods: food_rows })
      end

      private

      def system
        "#{BASE_SYSTEM}\nYou design healthy, realistic recipes for athletes, using only the foods you are given."
      end

      def prompt
        <<~TEXT
          Create exactly #{@brief.count} different recipes.
          #{Prompts.brief_block(brief_lines)}
          Rules:
          - Use only foods from the list below, referenced by their exact "food_id"; never invent foods.
          - 1 to 15 ingredients; "quantity_g" is the grams of the whole recipe (all servings), 1 to 1000.
          - "base_servings" is 1 to 12; "instructions" are numbered steps, at most 4000 characters.
          - Every diet in the brief holds for every ingredient; never use an excluded allergen.
          Candidate foods (id | name | allergens | kcal/100g):
          #{food_lines}
        TEXT
      end

      def brief_lines
        [ ("Diet: #{@brief.diet.join(", ")}" if @brief.diet.any?),
          ("Excluded allergens: #{@brief.forbidden_allergens.join(", ")}" if @brief.forbidden_allergens.any?),
          ("Meal: #{@brief.meal_type}" if @brief.meal_type.present?),
          ("Sport: #{@brief.sport}" if @brief.sport.present?),
          ("Goal: #{@brief.goal}" if @brief.goal.present?),
          ("Notes: #{@brief.notes}" if @brief.notes.present?) ]
      end

      def food_rows
        @foods.map do |food|
          { "id" => food.id, "name" => food.name, "allergens" => Array(food.allergens), "kcal_100g" => food.kcal_100g }
        end
      end

      def food_lines
        food_rows.map do |row|
          allergens = row["allergens"].presence&.join(", ") || "-"
          "#{row["id"]} | #{row["name"]} | #{allergens} | #{row["kcal_100g"]&.round || "?"}"
        end.join("\n")
      end

      def schema
        ingredient = Prompts.object(food_id: { type: "string" }, quantity_g: { type: "number" })
        Prompts.items_schema(
          name: { type: "string" },
          base_servings: { type: "integer" },
          instructions: { type: "string" },
          ingredients: { type: "array", items: ingredient }
        )
      end
    end
  end
end
