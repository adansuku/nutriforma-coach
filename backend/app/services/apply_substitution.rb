# frozen_string_literal: true

# Substitutes an exercise or meal: overwrites the plan row (the current plan is
# the simple truth the frontend renders) AND records a Substitution event (the
# preference signal for the MVP 3 AI). See docs/07-decisiones (decision 3).
#
# NUTRI-045: the replacement must be a published item of the global catalog;
# anything else (draft, private library item, unknown id) raises
# ActiveRecord::RecordNotFound (→ 404), so an athlete can never pull a
# coach's private content into their plan.
#
# NUTRI-054: a session or meal the coach locked (`allow_substitutions`
# false) raises ActiveRecord::RecordInvalid (→ 422) and writes nothing.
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
    reject_locked!
    replacement = find_replacement!
    ActiveRecord::Base.transaction do
      reject_forbidden_meal!(replacement)
      original_id = current_target_id
      overwrite!(replacement)
      @user.substitutions.create!(
        type: @kind, entity_id: @record.id, original_id: original_id,
        new_id: replacement.id, reason: @reason, source: "user"
      )
    end
  end

  private

  def exercise?
    @kind == "exercise"
  end

  def reject_locked!
    return if (exercise? ? @record.session : @record).allow_substitutions

    @record.errors.add(:base, :substitutions_locked)
    raise ActiveRecord::RecordInvalid, @record
  end

  def find_replacement!
    exercise? ? Exercise.global.published.find(@new_id) : Recipe.global.published.with_allergens.find(@new_id)
  end

  def current_target_id
    exercise? ? @record.exercise_id : @record.recipe_id
  end

  def overwrite!(replacement)
    column = exercise? ? :exercise_id : :recipe_id
    @record.update!(column => replacement.id)
  end

  def reject_forbidden_meal!(recipe)
    return unless @kind == "meal"

    profile = @user.profile
    return unless profile

    filter = Rules::RecipeFilter.new(diet_prefs: profile.diet_prefs, allergies: profile.allergies)
    return if filter.eligible?(recipe)

    @record.errors.add(:recipe_id, :forbidden_by_diet_or_allergy)
    raise ActiveRecord::RecordInvalid, @record
  end
end
