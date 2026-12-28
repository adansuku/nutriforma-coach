# frozen_string_literal: true

# Generates and persists a weekly TrainingPlan for a user, bridging the rules
# engine (pure) with the database (exercises in, plan out).
#
# `delta_volume_pct` (NUTRI-021): passed straight through to
# `Rules::TrainingPlanBuilder`, which scales strength sets within the level
# template's own [min, max] range — no prior-plan lookup needed here, unlike
# the nutrition side, because the template range is the absolute reference,
# not the previous week's value. Defaults to 0.0 (no adjustment).
#
# NUTRI-049: the MVP 1 engine only knows trail, road and strength (gym is
# planned as strength, NUTRI-115). With an active coach link, a profile whose
# sport is in the catalog but not `engine_supported` (boxing, padel…) raises
# `UnsupportedSport`: the coach plans it. Candidates are always limited to
# exercises the engine understands, so seeded boxing/Hyrox strength-type exercises never leak into its plans.
#
# NUTRI-108 (PROVISIONAL default): an athlete with no active coach link whose
# sport the engine can't plan gets the closest generic plan, i.e. the builder's
# non-runner template (all strength sessions, injuries respected).
class GenerateTrainingPlan
  # Exercise sports the engine may pick from, besides engine-supported ones
  # (nil sport is allowed too).
  GENERIC_SPORT = "general"

  # Whether the engine can plan this profile's sport (no sport counts as yes).
  def self.supports?(profile)
    profile.sport.blank? || Sport.engine_supported?(profile.sport)
  end

  # Whether this user can get an engine plan: a supported sport, or nobody else
  # to plan it (NUTRI-108). False without a profile.
  def self.plannable?(user)
    user.profile.present? && (supports?(user.profile) || user.active_coach_link.nil?)
  end

  def initialize(user, week: nil, delta_volume_pct: 0.0, config: Rules::Config.default)
    @user = user
    @week = week
    @delta_volume_pct = delta_volume_pct
    @config = config
  end

  def call
    persist(draft)
  end

  # The engine's week for the profile (Rules::TrainingPlanDraft), without
  # persisting anything (NUTRI-048: Calendar::EngineDraft writes it as a
  # coach operation). Raises UnsupportedSport like #call.
  def draft
    ensure_plannable!
    athlete = BuildAthlete.new(profile, config: @config).call
    Rules::TrainingPlanBuilder.new(
      athlete, exercise_candidates, excluded_muscle_groups: excluded_muscle_groups,
      volume_delta_pct: @delta_volume_pct, config: @config
    ).call
  end

  private

  def profile
    @user.profile || (raise ActiveRecord::RecordNotFound, "Profile required")
  end

  def ensure_plannable!
    sport = profile.sport # raises RecordNotFound without a profile
    raise UnsupportedSport, sport unless self.class.plannable?(@user)
  end

  # Published global exercises (never a private library item, NUTRI-045)
  # the engine understands, as plain candidates for the builder: no sport,
  # "general", or an engine-supported sport, and marked as a candidate
  # (NUTRI-114: the unreviewed exercises of db/catalog are not).
  def exercise_candidates
    Exercise.global.published
            .where(engine_candidate: true, sport: [ nil, GENERIC_SPORT, *Sport.engine_supported_keys ])
            .select(:id, :type, :sport, :level, :equipment, :muscle_group)
  end

  # R11 (safety): exclude exercises for the profile's active injury zones.
  # Same InjuryZoneMap used by ProcessCheckin, applied independently here so
  # newly-generated plans always respect current injuries, not just the week
  # a check-in happens to run.
  def excluded_muscle_groups
    Rules::InjuryZoneMap.for_areas(profile.injuries.pluck(:area))
  end

  # `find_or_initialize_by` (not `create!`): a retried job or a duplicate
  # check-in/injury trigger for the same week must not create a second plan.
  # A plan a coach wrote (NUTRI-048, origin not "engine") is never
  # overwritten: CoachPlanProtected, before anything is touched.
  def persist(draft)
    ActiveRecord::Base.transaction do
      plan = @user.training_plans.find_or_initialize_by(week: next_week)
      raise CoachPlanProtected, plan unless plan.origin == "engine"

      plan.starts_on ||= Time.zone.today # request zone (X-Time-Zone); jobs inherit the enqueuing request's zone
      plan.status = "active"
      plan.save!
      plan.sessions.destroy_all
      draft.sessions.each do |s|
        session = plan.sessions.create!(day: s.day, type: s.type, duration_minutes: s.duration_minutes)
        s.exercises.each do |e|
          session.session_exercises.create!(
            exercise_id: e.exercise_id, sets: e.sets, reps: e.reps,
            rpe: e.rpe, rest_seconds: e.rest_seconds, position: e.position
          )
        end
      end
      plan
    end
  end

  def next_week
    @week || ((@user.training_plans.maximum(:week) || 0) + 1)
  end
end
