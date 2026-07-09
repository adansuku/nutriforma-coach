# frozen_string_literal: true

# Generates and persists a weekly NutritionPlan for a user by orchestrating the
# rules engine (pure) with the database (recipes in, plan out).
class GenerateNutritionPlan
  def initialize(user, week: nil, config: Rules::Config.default)
    @user = user
    @week = week
    @config = config
  end

  def call
    athlete = BuildAthlete.new(profile, config: @config).call
    targets = macro_targets(athlete)
    draft = Rules::NutritionPlanBuilder.new(targets, recipe_candidates, config: @config).call

    persist(draft)
  end

  private

  def profile
    @user.profile || (raise ActiveRecord::RecordNotFound, "Profile required")
  end

  def macro_targets(athlete)
    kcal = Rules::CalorieCalculator.new(athlete, config: @config).target
    Rules::MacroCalculator.new(athlete, kcal, config: @config).call
  end

  # Published recipes as plain candidates for the builder.
  def recipe_candidates
    Recipe.published.select(:id, :kcal, :tags)
  end

  def persist(draft)
    ActiveRecord::Base.transaction do
      plan = @user.nutrition_plans.create!(
        starts_on: Date.current, week: next_week,
        target_kcal: draft.target_kcal, protein: draft.protein_g,
        carbs: draft.carbs_g, fat: draft.fat_g
      )
      draft.meals.each do |m|
        plan.meals.create!(recipe_id: m.recipe_id, day: m.day, type: m.type, servings: 1.0)
      end
      plan
    end
  end

  def next_week
    @week || ((@user.nutrition_plans.maximum(:week) || 0) + 1)
  end
end
