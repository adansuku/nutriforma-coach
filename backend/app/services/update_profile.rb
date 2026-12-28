# frozen_string_literal: true

# Edits the user's profile (PUT /v1/profiles).
#
# - `meal_times` (NUTRI-023) is a partial update: merged into the stored
#   overrides, so sending one meal keeps the others.
# - Regenerates the active week in place (NUTRI-021) only when a field that
#   feeds the generators changed and a plan already exists. The meal
#   schedule does not change what is planned, only when it is shown, so a
#   meal_times-only edit never regenerates (nor does an edit that changes
#   nothing). `food_aversions` (NUTRI-041) is informative: the generators do
#   not read it, so it never regenerates either; the same holds for
#   `secondary_goal` (NUTRI-042).
class UpdateProfile
  # Fields that do not affect plan generation.
  NON_GENERATION_FIELDS = %w[meal_times food_aversions secondary_goal updated_at].freeze

  def initialize(profile, attributes)
    @profile = profile
    @attributes = attributes.to_h.symbolize_keys
  end

  # Returns the saved profile; raises ActiveRecord::RecordInvalid (422).
  def call
    meal_times = @attributes.delete(:meal_times)
    @profile.assign_attributes(@attributes)
    @profile.merge_meal_times(meal_times) if meal_times
    regenerate = generation_fields_changed?
    @profile.save!
    enqueue_regeneration if regenerate && plans?
    @profile
  end

  private

  def generation_fields_changed?
    (@profile.changed - NON_GENERATION_FIELDS).any?
  end

  def plans?
    user.nutrition_plans.exists? || user.training_plans.exists?
  end

  def enqueue_regeneration
    RegenerateWeeklyPlansJob.perform_later(user.id, reason: "profile_changed")
  end

  def user
    @profile.user
  end
end
