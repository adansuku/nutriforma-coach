# frozen_string_literal: true

# Closes the weekly adjustment loop (NUTRI-021).
#
# Two triggers, two different targets:
# - `reason: "checkin"` (default): a check-in just produced an Adjustment (or
#   a no-op). Generates the *next* week for both plans, applying the
#   adjustment's deltas incrementally — this is "the weekly loop" itself.
#   The target week is `checkin.week + 1`, resolved once from the checkin's
#   own `week` column — never from `plans.maximum(:week)` at perform time,
#   which would drift to a different week on every retry (see "Idempotent"
#   below).
# - `reason: "profile_changed"` / `"injury_changed"`: the user's profile or
#   injuries changed between check-ins. Regenerates the *current* active
#   week in place (no new week, no Adjustment to apply) so R11 and
#   profile-driven settings (equipment, days_per_week...) take effect
#   immediately instead of waiting for the next check-in. An injury change
#   only affects the training plan (muscle-group exclusion); a profile
#   change can affect both.
#
# `checkin_id:` is the check-in that triggered it (ProcessCheckin since
# NUTRI-039, a coach's decision since NUTRI-061), so a late run targets that
# check-in's week + 1, not the latest one's; without it (the client was
# unlinked with a review pending) the latest check-in counts. A coached
# client's check-in enqueues nothing until the coach decides.
#
# NUTRI-049: a coached client whose sport the engine can't plan (boxing,
# padel…) gets its nutrition regenerated but no training plan — skipped
# quietly, not raised, so Sidekiq doesn't retry an event that can never
# succeed. Without an active coach link they get the generic training plan
# (NUTRI-108, see GenerateTrainingPlan.plannable?).
#
# NUTRI-044: a client whose coach plans for them (active link with
# `engine_plans` off) is skipped entirely — the coach's plans are never
# overwritten by the engine.
#
# NUTRI-048: a coach may write plans on the calendar (origin "coach",
# `week` = creation ordinal, possibly weeks ahead). The "current" week is
# the plan the app shows first (PlanListOrder#current_first by today), not
# the highest week number, and a target week whose plan a coach wrote is
# skipped (CoachPlanProtected, logged): the engine never overwrites it.
#
# Idempotent: both generators `find_or_initialize_by(week:)`, and the target
# week itself is derived from stable data (the triggering checkin's `week`,
# or the current plan week), never from a value this job's own prior
# run could have changed. Retrying this job for the same event always
# targets the same week and overwrites it with the same inputs. A failure is
# retried a few times and then reported (BoundedRetries, NUTRI-039).
class RegenerateWeeklyPlansJob < ApplicationJob
  include BoundedRetries

  queue_as :default

  def perform(user_id, reason: "checkin", checkin_id: nil)
    @generated = false
    user = User.find(user_id)
    return unless user.profile
    return if user.coach_managed_plans?

    case reason
    when "checkin" then regenerate_next_week(user, checkin_id)
    when "injury_changed" then regenerate_current_training_plan(user)
    when "profile_changed" then regenerate_current_week(user)
    end
  end

  private

  def regenerate_next_week(user, checkin_id)
    checkin = checkin_id ? user.checkins.find_by(id: checkin_id) : user.checkins.order(week: :desc).first
    return if checkin_id && checkin.nil?

    target_week = checkin ? checkin.week + 1 : 1
    adjustment = checkin&.adjustment

    generate_nutrition(user, week: target_week, delta_kcal_pct: delta_kcal_pct(adjustment))
    generate_training(user, week: target_week, delta_volume_pct: delta_volume_pct(adjustment))
    notice(user, "plan_generated", { week: target_week }, "plan_generated:#{target_week}")
  end

  def regenerate_current_training_plan(user)
    generate_training(user, week: current_week(user.training_plans))
    notice(user, "plan_adjusted_injury", {}, nil)
  end

  def regenerate_current_week(user)
    generate_nutrition(user, week: current_week(user.nutrition_plans))
    generate_training(user, week: current_week(user.training_plans))
  end

  def generate_nutrition(user, **options)
    skip_coach_plans(user) { GenerateNutritionPlan.new(user, **options).call }
  end

  def generate_training(user, **options)
    return unless GenerateTrainingPlan.plannable?(user)

    skip_coach_plans(user) { GenerateTrainingPlan.new(user, **options).call }
  end

  # NUTRI-029: a notice only when something was really generated (none when
  # every plan was skipped for being written by a coach).
  def notice(user, kind, payload, dedupe_key)
    return unless @generated

    Notify.call(user: user, kind: kind, payload: payload, dedupe_key: dedupe_key)
  end

  def skip_coach_plans(user)
    yield.tap { @generated = true }
  rescue CoachPlanProtected => e
    Rails.logger.info("[RegenerateWeeklyPlansJob] user=#{user.id} skipped #{e.plan.class.name} " \
                      "week=#{e.plan.week} origin=#{e.plan.origin}: written by a coach")
    nil
  end

  # Regenerating "in place" means the current week (the plan the app shows
  # first, NUTRI-048) if one exists, or the first week for a brand-new
  # profile with no plan yet. For engine-only plans this is the highest week.
  def current_week(plans)
    plans.current_first(Time.zone.today).first&.week || 1
  end

  # Stored as percentage points (e.g. -8 means -8%); the calculator wants a
  # fraction.
  def delta_kcal_pct(adjustment)
    (adjustment&.delta_kcal || 0) / 100.0
  end

  def delta_volume_pct(adjustment)
    adjustment&.delta_volume || 0.0
  end
end
