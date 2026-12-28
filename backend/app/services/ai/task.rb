# frozen_string_literal: true

module Ai
  # What a generation asks the AI and how its answer is checked (NUTRI-055):
  # the Ai::Request (prompt + schema) and the matching validator, built from
  # the stored brief. Exercises use the sport's metrics; recipes the
  # candidate foods of the organization's library (or the global catalog);
  # block kinds (NUTRI-056) are built by Ai::BlockTask.
  class Task
    attr_reader :request, :validator, :brief

    def initialize(generation)
      @brief = Brief.from_generation(generation)
      return block(generation) if @brief.block?

      @brief.exercise? ? exercises(@brief, generation) : recipes(@brief, generation)
    end

    private

    def block(generation)
      task = BlockTask.new(@brief, generation)
      @request = task.request
      @validator = task.validator
    end

    def exercises(brief, generation)
      metrics = Sport.metrics_for(brief.sport)
      @request = Prompts::Exercises.new(brief, allowed_metrics: metrics).request(model: generation.model)
      @validator = Validators::Exercise.new(sport: brief.sport, allowed_metrics: metrics, equipment: brief.equipment)
    end

    def recipes(brief, generation)
      foods = CandidateFoods.for(organization: generation.organization, brief: brief)
      @request = Prompts::Recipes.new(brief, foods: foods).request(model: generation.model)
      @validator = Validators::Recipe.new(foods: foods.to_h { |food| [ food.id, Array(food.allergens) ] },
                                          forbidden_allergens: brief.forbidden_allergens, tags: brief.recipe_tags)
    end
  end
end
