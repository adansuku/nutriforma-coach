# frozen_string_literal: true

module Ai
  module Validators
    # The facts an AI block plan is checked against (NUTRI-056), built by
    # Ai::BlockTask from the brief and the candidates, so that
    # Validators::BlockPlan needs no database:
    #   kind, weeks, days_per_week, level   from the brief;
    #   exercises  { id => { "name", "muscle_group" } } candidate exercises;
    #   recipes    { id => { "name", "tags", "allergens" } } candidate recipes;
    #   session_types        the sport's session types (others become nil);
    #   excluded_groups      muscle groups the injury areas exclude (R11);
    #   diet, forbidden_allergens;
    #   exercise_validator   a Validators::Exercise for new exercises;
    #   recipe_validator     a callable meal_type → Validators::Recipe;
    #   sets_max             the level's max sets (nil: no level, no check);
    #   volume_increase_max  training.weekly_volume_increase_max.
    BlockFacts = Data.define(:kind, :weeks, :days_per_week, :level, :exercises, :recipes, :session_types,
                             :excluded_groups, :diet, :forbidden_allergens, :exercise_validator,
                             :recipe_validator, :sets_max, :volume_increase_max) do
      def training?
        AiGeneration::TRAINING_BLOCK_KINDS.include?(kind)
      end

      def program?
        kind == "training_program"
      end
    end
  end
end
