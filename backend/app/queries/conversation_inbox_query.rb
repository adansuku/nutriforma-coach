# frozen_string_literal: true

# The coach side's message inbox of an organization (NUTRI-060) over the
# conversations in the user's reach (pass `policy_scope(Conversation)`):
#   rows          → the conversations with messages, newest first, with the
#                   link (coach, client) preloaded
#   last_messages → { conversation_id => its last Message }
#   unread        → { conversation_id => messages of the client the coach side
#                   has not read }, the same figure as the API's inbox
#   unread_total  → the sum, for the nav badge
class ConversationInboxQuery
  def initialize(conversations:, organization:)
    @conversations = conversations
    @organization = organization
  end

  def rows
    @rows ||= scoped.where.not(last_message_at: nil).includes(coach_client: %i[coach client])
                    .order(last_message_at: :desc, id: :desc).to_a
  end

  def last_messages
    @last_messages ||= Message.where(conversation_id: rows.map(&:id))
                              .select("DISTINCT ON (conversation_id) messages.*")
                              .order(:conversation_id, created_at: :desc, id: :desc).index_by(&:conversation_id)
  end

  def unread
    @unread ||= Message.joins(conversation: :coach_client)
                       .where(conversations: { id: scoped.select(:id) }, coach_clients: { organization_id: @organization.id })
                       .where("messages.sender_id = coach_clients.client_id")
                       .where("conversations.coach_read_at IS NULL OR messages.created_at > conversations.coach_read_at")
                       .group("messages.conversation_id").count
  end

  def unread_total
    unread.values.sum
  end

  private

  def scoped
    @conversations.joins(:coach_client).where(coach_clients: { organization_id: @organization.id })
  end
end
