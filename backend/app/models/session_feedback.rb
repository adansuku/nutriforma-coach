# frozen_string_literal: true

# The athlete's feedback on a session of their plan (NUTRI-054): one row per
# (user, session). "Done" is a Completion, not this row; a session counts as
# skipped when `skipped` is set and it is not completed. session_id has no FK
# so the row survives the in-place regeneration of the plan.
# See docs/02-datos/esquema-bd.md → SESSION_FEEDBACK.
class SessionFeedback < ApplicationRecord
  RPE_RANGE = (1..10)
  MAX_COMMENT_LENGTH = 1000

  belongs_to :user

  validates :session_id, :plan_id, presence: true
  validates :skipped, inclusion: { in: [ true, false ] }
  validates :rpe, numericality: { only_integer: true, in: RPE_RANGE }, allow_nil: true
  validates :comment, length: { maximum: MAX_COMMENT_LENGTH }

  # { session_id => SessionFeedback } of one client, in one query.
  def self.by_session(user_id, session_ids)
    where(user_id: user_id, session_id: session_ids).index_by(&:session_id)
  end
end
