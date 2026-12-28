# frozen_string_literal: true

module Messages
  # Marks the conversation as read for the side of `user` (NUTRI-060): stamps
  # `client_read_at` / `coach_read_at` and reads that side's `message_new`
  # notices of the conversation. Who may call it is decided by
  # ConversationPolicy#read?. → the conversation.
  class MarkRead
    def initialize(conversation:, user:)
      @conversation = conversation
      @side = conversation.side_of(user)
    end

    def call
      now = Time.current
      @conversation.update!(attribute => now)
      notice_owner.notices.unread.where(kind: "message_new")
                  .where("payload->>'conversation_id' = ?", @conversation.id)
                  .update_all(read_at: now, updated_at: now)
      @conversation
    end

    private

    def attribute
      @side == :client ? :client_read_at : :coach_read_at
    end

    # Notices go to the client, or to the link's coach for the coach side.
    def notice_owner
      link = @conversation.coach_client
      @side == :client ? link.client : link.coach
    end
  end
end
