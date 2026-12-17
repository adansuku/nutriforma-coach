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
#
# NUTRI-022: candidates are filtered by the profile's diet_prefs/allergies
# (Rules::RecipeFilter) before the builder picks among them — a slot with
# no eligible candidate is skipped rather than filled with something
# forbidden. `#call` keeps returning the persisted plan (unchanged
# contract for existing callers); `#unfilled_meals` is readable after
# `#call` for the caller that wants to report the gaps (empty when the
# profile has no restrictions, or every slot was covered).
class GenerateNutritionPlan
  attr_reader :unfilled_meals

  def initialize(user, week: nil, delta_kcal_pct: 0.0, config: Rules::Config.default)
    @user = user
    @week = week
    @delta_kcal_pct = delta_kcal_pct
    @config = config
    @unfilled_meals = []
  end

  def call
    persist(draft)
  end

  # The engine's week for the profile (Rules::NutritionPlanDraft), without
  # persisting anything (NUTRI-048: Calendar::EngineDraft writes it as a
  # coach operation). Sets #unfilled_meals like #call.
  def draft
    athlete = BuildAthlete.new(profile, config: @config).call
    targets = macro_targets(athlete)
    Rules::NutritionPlanBuilder.new(targets, recipe_candidates, config: @config).call.tap do |draft|
      @unfilled_meals = draft.unfilled_meals
    end
  end

  private

  def profile
    @user.profile || (raise ActiveRecord::RecordNotFound, "Profile required")
  end

  def macro_targets(athlete)
    calculator = Rules::CalorieCalculator.new(athlete, config: @config)
    # A coach's plan may have no targets (NUTRI-048): then from scratch.
    base = previous_plan&.target_kcal
    kcal = base ? calculator.target_with_delta(base, @delta_kcal_pct) : calculator.target
    Rules::MacroCalculator.new(athlete, kcal, config: @config).call
  end

  # The most recent plan before the one being generated — the base the
  # delta applies on top of. Nil for a user's first week (falls back to a
  # from-scratch calculation).
  def previous_plan
    @previous_plan ||= @user.nutrition_plans.where(week: ...next_week).order(:week).last
  end

  # Published global recipes (never a private library item, NUTRI-045)
  # eligible for the profile's diet/allergies, as plain candidates for the
  # builder.
  def recipe_candidates
    filter = Rules::RecipeFilter.new(diet_prefs: profile.diet_prefs, allergies: profile.allergies)
    Recipe.global.published.with_allergens.select { |r| filter.eligible?(r) }
  end

  # `find_or_initialize_by` (not `create!`): a retried job or a duplicate
  # check-in for the same week must not create a second plan row.
  # A plan a coach wrote (NUTRI-048, origin not "engine") is never
  # overwritten: CoachPlanProtected, before anything is touched.
  def persist(draft)
    ActiveRecord::Base.transaction do
      plan = @user.nutrition_plans.find_or_initialize_by(week: next_week)
      raise CoachPlanProtected, plan unless plan.origin == "engine"

      plan.starts_on ||= Time.zone.today # request zone (X-Time-Zone); jobs inherit the enqueuing request's zone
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
