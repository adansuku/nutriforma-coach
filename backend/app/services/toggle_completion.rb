# frozen_string_literal: true

# Marks or unmarks an exercise, a session or a meal of the user's plan as done
# (NUTRI-024). Records a Completion event instead of touching the plan row, so
# the history survives the in-place regeneration of the week.
#
# Idempotent both ways: marking twice keeps one row; unmarking something not
# marked is a no-op.
#
# Session rule: marking the last pending exercise of a session auto-completes
# the session (source "auto"); unmarking an exercise only removes that
# session completion if it was "auto" (a manual one stays). Marking a session
# by hand never touches its exercises.
#
# Feedback (NUTRI-054): completing a session, by any path, resets `skipped`;
# removing its completion clears the RPE and keeps the comment.
class ToggleCompletion
  KIND_BY_CLASS = { "SessionExercise" => "exercise", "Session" => "session", "Meal" => "meal" }.freeze

  # record: the SessionExercise, Session or Meal row (already owned/authorized)
  # completed: true to mark, false to unmark
  def initialize(user, record:, completed:)
    @user = user
    @record = record
    @completed = completed
    @kind = KIND_BY_CLASS.fetch(record.class.name)
  end

  # Returns the Completion when marked, nil when unmarked.
  def call
    ActiveRecord::Base.transaction do
      lock_session! unless @kind == "meal"
      @completed ? mark : unmark
    end
  end

  private

  def mark
    completion = find_or_create(@kind, @record.id, attributes_for_record)
    session_done!(completion) if @kind == "session"
    auto_complete_session! if @kind == "exercise"
    completion
  end

  def session_done!(completion)
    claim_auto_session!(completion)
    update_feedback(@record.id, skipped: false)
  end

  def update_feedback(session_id, attributes)
    SessionFeedback.where(user_id: @user.id, session_id: session_id)
                   .update_all(attributes.merge(updated_at: Time.current))
  end

  # A manual mark on a session that was auto-completed takes ownership of it,
  # so unmarking an exercise afterwards no longer reopens the session.
  def claim_auto_session!(completion)
    completion.update!(source: "user") if completion.source == "auto"
  end

  def unmark
    @user.completions.where(kind: @kind, entity_id: @record.id).destroy_all
    update_feedback(@record.id, rpe: nil) if @kind == "session"
    reopen_auto_session! if @kind == "exercise"
    nil
  end

  def reopen_auto_session!
    removed = @user.completions.where(kind: "session", entity_id: @record.session_id, source: "auto").destroy_all
    update_feedback(@record.session_id, rpe: nil) if removed.any?
  end

  # Serializes concurrent marks of exercises of the same session, so the
  # "last pending exercise" check cannot be missed by two parallel requests.
  def lock_session!
    (@kind == "exercise" ? @record.session : @record).lock!
  end

  def auto_complete_session!
    session = @record.session
    exercise_ids = session.session_exercises.pluck(:id)
    done = @user.completions.where(kind: "exercise", entity_id: exercise_ids).count
    return unless done == exercise_ids.size

    find_or_create("session", session.id, session_attributes(session).merge(source: "auto"))
    update_feedback(session.id, skipped: false)
  end

  # find first (the common idempotent repeat), then create_or_find_by! which
  # wraps the insert in a savepoint and resolves a race on the unique index.
  def find_or_create(kind, entity_id, attributes)
    scope = @user.completions
    scope.find_by(kind: kind, entity_id: entity_id) ||
      scope.create_or_find_by!(kind: kind, entity_id: entity_id) do |c|
        c.assign_attributes({ completed_at: Time.current }.merge(attributes))
      end
  end

  def attributes_for_record
    case @kind
    when "exercise" then exercise_attributes
    when "session" then session_attributes(@record)
    else meal_attributes
    end
  end

  def exercise_attributes
    session_attributes(@record.session).merge(catalog_id: @record.exercise_id)
  end

  def session_attributes(session)
    plan = session.training_plan
    { plan_id: plan.id, week: plan.week, day: session.day }
  end

  # Macro snapshot at mark time (stable history for the MVP 3 AI); the daily
  # "consumed" shown to the user is computed live by DayIntakeQuery.
  def meal_attributes
    plan = @record.nutrition_plan
    macros = DayIntakeQuery.meal_macros(@record)
    { plan_id: plan.id, week: plan.week, day: @record.day, catalog_id: @record.recipe_id,
      kcal: macros[:kcal].round, protein: macros[:protein].round(1),
      carbs: macros[:carbs].round(1), fat: macros[:fat].round(1) }
  end
end
