# frozen_string_literal: true

# Generates and persists a weekly NutritionPlan for a user by orchestrating the
# rules engine (pure) with the database (recipes in, plan out).
#
# `delta_kcal_pct` (NUTRI-021): when given alongside a prior plan for this
# user, the new target applies that delta incrementally to the prior plan's
# `target_kcal` instead of recalculating from TDEE from scratch — see
# context/decisions/incremental-weekly-adjustment.md. Defaults to 0.0 (no
# adjustment), which keeps today's from-scratch behavior when there's no
# prior plan.
class GenerateNutritionPlan
  def initialize(user, week: nil, delta_kcal_pct: 0.0, config: Rules::Config.default)
    @user = user
    @week = week
    @delta_kcal_pct = delta_kcal_pct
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
    calculator = Rules::CalorieCalculator.new(athlete, config: @config)
    kcal = previous_plan ? calculator.target_with_delta(previous_plan.target_kcal, @delta_kcal_pct) : calculator.target
    Rules::MacroCalculator.new(athlete, kcal, config: @config).call
  end

  # The most recent plan before the one being generated — the base the
  # delta applies on top of. Nil for a user's first week (falls back to a
  # from-scratch calculation).
  def previous_plan
    @previous_plan ||= @user.nutrition_plans.where(week: ...next_week).order(:week).last
  end

  # Published recipes as plain candidates for the builder.
  def recipe_candidates
    Recipe.published.select(:id, :kcal, :tags)
  end

  # `find_or_initialize_by` (not `create!`): a retried job or a duplicate
  # check-in for the same week must not create a second plan row.
  def persist(draft)
    ActiveRecord::Base.transaction do
      plan = @user.nutrition_plans.find_or_initialize_by(week: next_week)
      plan.starts_on ||= Date.current
      plan.target_kcal = draft.target_kcal
      plan.protein = draft.protein_g
      plan.carbs = draft.carbs_g
      plan.fat = draft.fat_g
      plan.save!
      plan.meals.destroy_all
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
