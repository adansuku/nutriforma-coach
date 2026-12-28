# frozen_string_literal: true

module Ai
  # Deterministic stand-in for the AI API (NUTRI-055), used in test and in
  # development without ANTHROPIC_API_KEY. Builds a valid answer from the
  # request context alone: recipes of 2–4 candidate foods, exercises of the
  # brief's sport with its allowed metrics, block plans from the candidates
  # (Ai::FakeBlockPlan, NUTRI-056). Fixed token counts.
  class FakeClient
    INPUT_TOKENS = 1200
    OUTPUT_TOKENS = 800
    GRAMS = [ 120, 80, 60, 40 ].freeze

    def generate(request)
      data = request.task == :blocks ? FakeBlockPlan.new(request.context).call : { "items" => items(request) }
      Response.new(data: JSON.parse(JSON.generate(data)), input_tokens: INPUT_TOKENS,
                   output_tokens: OUTPUT_TOKENS, model: request.model)
    end

    private

    def items(request)
      brief = request.context.fetch(:brief).to_h.stringify_keys
      Array.new(brief.fetch("count").to_i) do |index|
        request.task == :recipes ? recipe(index, brief, request.context.fetch(:foods)) : exercise(index, brief, request.context)
      end
    end

    def recipe(index, brief, foods)
      picked = Array.new([ 2 + (index % 3), foods.size ].min) { |offset| foods[(index + offset) % foods.size] }
      {
        "name" => "Receta IA #{index + 1} · #{brief["goal"].presence || "equilibrada"}",
        "base_servings" => 1 + (index % 2),
        "instructions" => "1. Prepara los ingredientes.\n2. Cocina a fuego medio.\n3. Sirve al momento.",
        "ingredients" => picked.each_with_index.map do |food, position|
          { "food_id" => food["id"], "quantity_g" => GRAMS[position] }
        end
      }
    end

    def exercise(index, brief, context)
      {
        "name" => "Ejercicio IA #{index + 1} · #{brief["sport"]}",
        "type" => ::Exercise::TYPES[index % ::Exercise::TYPES.size],
        "muscle_group" => ::Exercise::MUSCLE_GROUPS[index % ::Exercise::MUSCLE_GROUPS.size],
        "equipment" => brief["equipment"].presence || "gym",
        "sport" => brief["sport"],
        "level" => brief["level"].presence || "intermediate",
        "metrics" => Array(context[:allowed_metrics]).first(3)
      }
    end
  end
end
