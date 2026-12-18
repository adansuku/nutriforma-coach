# frozen_string_literal: true

# Puts a session back to pending (NUTRI-054): no completion, no feedback.
# Idempotent. Exercise marks stay.
class ClearSessionFeedback
  # session: the Session row (already owned/authorized)
  def initialize(user, session:)
    @user = user
    @session = session
  end

  def call
    ActiveRecord::Base.transaction do
      ToggleCompletion.new(@user, record: @session, completed: false).call
      SessionFeedback.where(user_id: @user.id, session_id: @session.id).delete_all
    end
  end
end
