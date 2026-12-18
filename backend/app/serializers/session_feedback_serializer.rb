# frozen_string_literal: true

# A session's feedback (NUTRI-054). `feedbacks` is a { session_id =>
# SessionFeedback } lookup, so serializers call it per row without queries.
class SessionFeedbackSerializer
  # skipped + feedback ({ rpe, comment }, null when there is neither).
  def self.state(feedbacks, session_id, completed:)
    feedback = feedbacks[session_id]
    detail = { rpe: feedback.rpe, comment: feedback.comment } if feedback && (feedback.rpe || feedback.comment)
    { skipped: !completed && feedback&.skipped == true, feedback: detail }
  end

  # PUT|DELETE /v1/sessions/:id/feedback
  def self.call(session, completions, feedbacks)
    completion = CompletionSerializer.state(completions, session.id)
    { session_id: session.id, **completion, **state(feedbacks, session.id, completed: completion[:completed]) }
  end
end
