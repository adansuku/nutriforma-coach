# frozen_string_literal: true

# Persists a weekly check-in, runs the rules engine to compute the adjustment,
# and stores it. Bridges AR (checkin + history) with the pure AdjustmentEngine.
#
# NUTRI-061: for a coached client (active link at check-in time) the engine's
# proposal is held in a CheckinReview instead: no Adjustment and no plan
# regeneration until the coach decides (Checkins::DecideReview).
#
# → [checkin, adjustment (nil when nothing was applied), review (nil for a
#   solo athlete)]
class ProcessCheckin
  def initialize(user, params, config: Rules::Config.default)
    @user = user
    @params = params
    @config = config
  end

  def call
    checkin, adjustment, review = ActiveRecord::Base.transaction do
      # Locked before anything is written: a concurrent unlink, decision or
      # check-in of this client waits for this one.
      link = lock_coach_link
      checkin = @user.checkins.create!(@params)
      proposal = compute_adjustment(checkin)
      supersede_pending_reviews
      review = open_review(checkin, link, proposal) if link
      persist_adjustment(checkin, proposal) unless link
      notify(checkin, review)
      [ checkin, checkin.adjustment, review ]
    end

    # Enqueued after the transaction commits (NUTRI-021): a job that reads
    # this checkin/adjustment must never see them mid-transaction, and a
    # rollback must never leave an orphaned job referencing a checkin that
    # was never actually persisted. With the check-in's id, so a late retry
    # still plans the week after this one and not after a newer check-in.
    RegenerateWeeklyPlansJob.perform_later(@user.id, checkin_id: checkin.id) unless review

    [ checkin, adjustment, review ]
  end

  private

  # NUTRI-029: inside the transaction, so a rollback leaves no notice. The
  # check-in just sent settles any "check-in pending" reminder still unread.
  def notify(checkin, review)
    @user.notices.unread.where(kind: "checkin_pending").update_all(read_at: Time.current, updated_at: Time.current)
    if review
      create_notice("checkin_in_review", { checkin_id: checkin.id }, checkin)
    else
      adjustment = checkin.adjustment
      create_notice("checkin_processed", adjustment_payload(adjustment), checkin)
    end
    notify_coach(checkin)
  end

  # NUTRI-059: the coach of a coached client learns of the check-in (in-app and
  # email per their preferences); nothing for a solo athlete.
  def notify_coach(checkin)
    Notify::ToCoach.call(client: @user, kind: "checkin_received", payload: { checkin_id: checkin.id, week: checkin.week },
                         dedupe_key: "checkin_received:#{checkin.id}")
  end

  def adjustment_payload(adjustment)
    return { adjustment_id: nil, rule: nil, delta_kcal: nil, delta_volume: nil, notes: nil } unless adjustment

    { adjustment_id: adjustment.id, rule: adjustment.rule, delta_kcal: adjustment.delta_kcal,
      delta_volume: adjustment.delta_volume, notes: adjustment.notes }
  end

  def create_notice(kind, payload, checkin)
    Notify.call(user: @user, kind: kind, payload: payload, dedupe_key: "#{kind}:#{checkin.id}")
  end

  def lock_coach_link
    link = @user.active_coach_link
    return unless link

    link.lock!
    link if link.active?
  end

  # One pending review per client: the newest check-in wins.
  def supersede_pending_reviews
    CheckinReview.proposed.of_client(@user.id).update_all(status: "superseded", updated_at: Time.current)
  end

  def open_review(checkin, link, proposal)
    checkin.create_review!(coach_client: link, **engine_values(proposal))
  end

  def compute_adjustment(checkin)
    context = build_context(checkin)
    Rules::AdjustmentEngine.new(context, config: @config).call
  end

  # Build the engine context from the check-in plus recent history (weight
  # trend, weeks in deficit, hysteresis).
  def build_context(checkin)
    Rules::CheckinContext.new(
      goal: @user.profile&.goal,
      adherence: checkin.adherence,
      adherence_pct: adherence_pct(checkin),
      weight_trend_pct: weight_trend_pct(checkin),
      energy: checkin.energy, hunger: checkin.hunger, sleep: checkin.sleep,
      rpe: checkin.rpe, performance: checkin.performance,
      digest_bloating: checkin.digest_bloating, digest_transit: checkin.digest_transit,
      weeks_in_deficit: weeks_in_deficit,
      weeks_since_last_adjustment: weeks_since_last_adjustment(checkin),
      workouts_done: checkin.workouts_done, workouts_planned: workouts_planned(checkin),
      injured_muscle_groups: injured_muscle_groups,
      weeks_injury_persisting: weeks_injury_persisting(checkin),
      current_phase: current_phase
    )
  end

  # The phase_type of the profile's active Goal phase covering today, or nil
  # if there's no Goal or no phase currently spans today (see NUTRI-013).
  def current_phase
    goal = @user.profile&.goals&.find_by(status: "active")
    goal&.phases&.find_by("starts_on <= ? AND ends_on >= ?", Date.current, Date.current)&.phase_type
  end

  # R11 (new injury/discomfort) reads active Injury#area from the profile,
  # not the checkin's own free-text discomfort field (see NUTRI-002 decision).
  def injured_muscle_groups
    areas = @user.profile&.injuries&.pluck(:area) || []
    Rules::InjuryZoneMap.for_areas(areas)
  end

  # Weeks of check-in history since the oldest active injury was reported —
  # derived at read time, no persisted "persisting" state (see NUTRI-002
  # closed decision: "se deriva en caliente a partir del historial"). Counts
  # this check-in plus every prior one submitted after the injury existed.
  def weeks_injury_persisting(checkin)
    injuries = @user.profile&.injuries
    return 0 if injuries.blank?

    oldest_injury_at = injuries.minimum(:created_at)
    return 0 unless oldest_injury_at

    @user.checkins.where(id: checkin.id).or(@user.checkins.where("created_at >= ?", oldest_injury_at)).count
  end

  # 1-5 adherence scale mapped to a percentage (5 -> 100%).
  def adherence_pct(checkin)
    (checkin.adherence.to_i / 5.0 * 100).round
  end

  # Weekly % weight change vs the check-in `trend_weeks` ago.
  def weight_trend_pct(checkin)
    weeks = @config.get("checkin", "trend_weeks")
    past = @user.checkins.where(week: checkin.week - weeks).order(:week).last
    return 0.0 unless past&.weight && checkin.weight

    ((checkin.weight - past.weight) / past.weight / weeks * 100).round(2)
  end

  def weeks_in_deficit
    @user.profile&.goal == "lose_fat" ? @user.checkins.count : 0
  end

  def weeks_since_last_adjustment(checkin)
    last = @user.checkins.joins(:adjustment).where.not(id: checkin.id).order(:week).last
    last ? (checkin.week - last.week) : 99
  end

  def workouts_planned(_checkin)
    # The current plan, as in the plan list: a coach may lay weeks ahead.
    @user.training_plans.current_first(Time.zone.today).first&.sessions&.count || 0
  end

  def persist_adjustment(checkin, adjustment)
    return unless adjustment.applied?

    checkin.create_adjustment!(date: checkin.date || Date.current, **engine_values(adjustment))
  end

  def engine_values(adjustment)
    {
      delta_kcal: (adjustment.delta_kcal_pct * 100).round, # store as % points for now
      delta_volume: adjustment.delta_volume_pct,
      notes: (I18n.t(adjustment.notes_key) if adjustment.applied?),
      rule: adjustment.rule
    }
  end
end
