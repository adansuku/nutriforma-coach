# frozen_string_literal: true

# Substitutes an exercise or meal: overwrites the plan row (the current plan is
# the simple truth the frontend renders) AND records a Substitution event (the
# preference signal for the MVP 3 AI). See docs/07-decisiones (decision 3).
#
# NUTRI-022 (meal only): rejects a replacement recipe that violates the
# user's diet/allergies — a safety net on top of GET /recipes already
# excluding forbidden options, in case a client sends a recipe_id it
# didn't get from that filtered list.
class ApplySubstitution
  # kind: "exercise" or "meal"
  # record: the SessionExercise or Meal row to change
  # new_id: the replacement exercise_id / recipe_id
  def initialize(user, kind:, record:, new_id:, reason: nil)
    @user = user
    @kind = kind
    @record = record
    @new_id = new_id
    @reason = reason
  end

  def call
    ActiveRecord::Base.transaction do
      reject_forbidden_meal!
      original_id = current_target_id
      overwrite!
      @user.substitutions.create!(
        type: @kind, entity_id: @record.id, original_id: original_id,
        new_id: @new_id, reason: @reason, source: "user"
      )
    end
  end

  private

  def current_target_id
    @kind == "exercise" ? @record.exercise_id : @record.recipe_id
  end

  def overwrite!
    column = @kind == "exercise" ? :exercise_id : :recipe_id
    @record.update!(column => @new_id)
  end

  def reject_forbidden_meal!
    return unless @kind == "meal"

    profile = @user.profile
    return unless profile

    filter = Rules::RecipeFilter.new(diet_prefs: profile.diet_prefs, allergies: profile.allergies)
    recipe = Recipe.with_allergens.find(@new_id)
    return if filter.eligible?(recipe)

    @record.errors.add(:recipe_id, :forbidden_by_diet_or_allergy)
    raise ActiveRecord::RecordInvalid, @record
  end
end
