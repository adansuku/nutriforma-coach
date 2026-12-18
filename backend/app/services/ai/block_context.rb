# frozen_string_literal: true

module Ai
  # Everything a block generation (NUTRI-056) is built from, read once from
  # the database: the brief, the candidate rows (Ai::CandidateExercises /
  # CandidateRecipes / CandidateFoods, plain hashes), the sport's metrics and
  # session types, the muscle groups the injuries exclude (R11) and the
  # training rules (config/rules_engine.yml → training). Feeds
  # Prompts::Blocks, Validators::BlockFacts and, as #to_h (the request
  # context), Ai::FakeClient.
  class BlockContext
    attr_reader :brief, :exercises, :recipes, :foods, :allowed_metrics, :session_types, :excluded_groups

    def initialize(brief, organization)
      @brief = brief
      @excluded_groups = Rules::InjuryZoneMap.for_areas(brief.injury_areas)
      @allowed_metrics = Sport.metrics_for(brief.sport)
      @session_types = brief.sport.present? ? Sport.session_types_for(brief.sport) : []
      @exercises = brief.training_block? ? exercise_rows(organization) : []
      @recipes = brief.nutrition_block? ? recipe_rows(organization) : []
      @foods = brief.nutrition_block? ? food_rows(organization) : []
    end

    # strength_by_level sets [min, max] of the brief's level (nil without one).
    def sets_range
      level = brief.level.presence
      level && Array(training("strength_by_level").dig(level, "sets")).presence
    end

    def deload_every_weeks
      training("deload_every_weeks")
    end

    def volume_increase_max
      training("weekly_volume_increase_max").to_f
    end

    def to_h
      { brief: brief.to_h, exercises: exercises, recipes: recipes, foods: foods, allowed_metrics: allowed_metrics,
        session_types: session_types, excluded_groups: excluded_groups, sets_range: sets_range,
        deload_every_weeks: deload_every_weeks }
    end

    private

    def training(key)
      Rules::Config.default.get("training", key)
    end

    def exercise_rows(organization)
      CandidateExercises.for(organization: organization, brief: brief).map do |exercise|
        { "id" => exercise.id, "name" => exercise.name, "muscle_group" => exercise.muscle_group,
          "equipment" => exercise.equipment, "level" => exercise.level }
      end
    end

    def recipe_rows(organization)
      CandidateRecipes.for(organization: organization, brief: brief).map do |recipe|
        { "id" => recipe.id, "name" => recipe.name, "meal_tags" => Array(recipe.tags) & ::Recipe::MEAL_TAGS,
          "tags" => Array(recipe.tags), "kcal" => recipe.kcal, "allergens" => Array(recipe.allergens) }
      end
    end

    def food_rows(organization)
      CandidateFoods.for(organization: organization, brief: brief).map do |food|
        { "id" => food.id, "name" => food.name, "allergens" => Array(food.allergens), "kcal_100g" => food.kcal_100g }
      end
    end
  end
end
