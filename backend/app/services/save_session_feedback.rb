# frozen_string_literal: true

# The athlete reports a session as done or skipped (NUTRI-054). rpe and
# comment replace the stored ones (nil clears them).
#   done    → marks the session completed (ToggleCompletion);
#   skipped → removes the session completion (exercise marks stay) and
#             ignores the rpe.
# Invalid values raise ActiveRecord::RecordInvalid (→ 422), nothing written.
class SaveSessionFeedback
  STATUSES = %w[done skipped].freeze

  # session: the Session row (already owned/authorized)
  def initialize(user, session:, status:, rpe: nil, comment: nil)
    @user = user
    @session = session
    @status = status
    @rpe = rpe
    @comment = comment
  end

  def call
    ActiveRecord::Base.transaction do
      @session.lock!
      feedback = build_feedback
      @status == "done" ? complete! : uncomplete!
      feedback.save!
      notify_coach(feedback)
      feedback
    end
  end

  private

  # NUTRI-059: the coach hears of a completed or skipped session. Once per
  # session and outcome: saving the feedback again sends nothing new.
  def notify_coach(feedback)
    kind = feedback.skipped ? "session_skipped" : "session_completed"
    Notify::ToCoach.call(client: @user, kind: kind, dedupe_key: "#{kind}:#{@session.id}",
                         payload: { session_id: @session.id, session_name: @session.name, rpe: feedback.rpe })
  end

  # Validated before anything else is written.
  def build_feedback
    feedback = SessionFeedback.find_or_initialize_by(user_id: @user.id, session_id: @session.id)
    reject!(feedback, :base, :invalid_status) unless STATUSES.include?(@status)
    reject!(feedback, :comment, :invalid) unless @comment.nil? || @comment.is_a?(String)
    reject!(feedback, :rpe, :not_an_integer) if @status == "done" && !(@rpe.nil? || @rpe.is_a?(Integer))

    feedback.assign_attributes(plan_id: @session.training_plan_id, skipped: @status == "skipped",
                               rpe: (@rpe if @status == "done"), comment: clean_comment)
    feedback.validate!
    feedback
  end

  # PostgreSQL text can't hold NUL bytes.
  def clean_comment
    @comment&.delete("\u0000")&.strip.presence
  end

  def reject!(feedback, attribute, error)
    feedback.errors.add(attribute, error)
    raise ActiveRecord::RecordInvalid, feedback
  end

  # Only when pending: commenting on an auto-completed session must not turn
  # it into a manual one (unchecking an exercise still reopens it).
  def complete!
    return if @user.completions.exists?(kind: "session", entity_id: @session.id)

    ToggleCompletion.new(@user, record: @session, completed: true).call
  end

  def uncomplete!
    @user.completions.where(kind: "session", entity_id: @session.id).destroy_all
  end
end
