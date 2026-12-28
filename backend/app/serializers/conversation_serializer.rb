# frozen_string_literal: true

# A conversation as seen from `side` (:client or :coach), NUTRI-060. `id` is
# nil for an archived link that never had one. `read_only` is true once the
# link is archived. Used by the client app, the client's file and the inbox.
class ConversationSerializer
  def self.call(conversation, side:, unread_count: nil, last_message: nil)
    link = conversation.coach_client
    {
      id: conversation.id, coach_client_id: link.id, status: link.status, read_only: !link.active?,
      coach: person(link.coach), client: person(link.client),
      last_message_at: conversation.last_message_at&.iso8601(6),
      last_message: last_message && { body: last_message.body.truncate(140), from: last_message.sender_id == link.client_id ? "client" : "coach",
                                      created_at: last_message.created_at.iso8601(6) },
      unread_count: unread_count || conversation.unread_count(side),
      poll_interval_seconds: Conversation::POLL_INTERVAL_SECONDS
    }
  end

  def self.person(user)
    user && { id: user.id, name: user.name.presence || user.email }
  end
  private_class_method :person
end
