# frozen_string_literal: true

module Ai
  # The request and validator of a block generation (NUTRI-056), used by
  # Ai::Task: the context (Ai::BlockContext) becomes the prompt
  # (Prompts::Blocks) and the facts the answer is checked against
  # (Validators::BlockPlan).
  class BlockTask
    attr_reader :request, :validator, :brief

    def initialize(brief, generation)
      @brief = brief
      context = BlockContext.new(brief, generation.organization)
      @request = Prompts::Blocks.new(context).request(model: generation.model)
      @validator = Validators::BlockPlan.new(facts(context))
    end

    private

    def facts(context)
      Validators::BlockFacts.new(
        kind: brief.kind, weeks: brief.weeks, days_per_week: brief.days_per_week, level: brief.level,
        exercises: context.exercises.to_h { |row| [ row["id"].downcase, row ] },
        recipes: context.recipes.to_h { |row| [ row["id"].downcase, row ] },
        session_types: context.session_types, excluded_groups: context.excluded_groups,
        diet: brief.diet, forbidden_allergens: brief.forbidden_allergens,
        exercise_validator: Validators::Exercise.new(sport: brief.sport, allowed_metrics: context.allowed_metrics,
                                                     equipment: brief.equipment),
        recipe_validator: recipe_validator(context), sets_max: context.sets_range&.last,
        volume_increase_max: context.volume_increase_max
      )
    end

    # New recipes are tagged with the diet and their own meal slot.
    def recipe_validator(context)
      foods = context.foods.to_h { |food| [ food["id"].downcase, food["allergens"] ] }
      lambda do |meal_type|
        tags = (brief.diet + [ (meal_type if ::Recipe::MEAL_TAGS.include?(meal_type)) ]).compact.uniq
        Validators::Recipe.new(foods: foods, forbidden_allergens: brief.forbidden_allergens, tags: tags)
      end
    end
  end
end
