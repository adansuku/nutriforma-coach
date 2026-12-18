# frozen_string_literal: true

module V1
  # Inbox of the coach side of an organization (NUTRI-060): the conversations
  # with messages of the clients the user reaches, newest first, with the
  # unread count of the coach side.
  # GET /v1/organizations/:organization_id/conversations
  class OrganizationConversationsController < BaseController
    after_action :verify_authorized

    def index
      authorize organization, :index?, policy_class: ConversationPolicy
      conversations = policy_scope(Conversation).joins(:coach_client)
                                                .where(coach_clients: { organization_id: organization.id })
                                                .where.not(last_message_at: nil)
                                                .includes(coach_client: %i[coach client])
                                                .order(last_message_at: :desc, id: :desc).to_a
      render json: { conversations: serialize(conversations), unread_count: unread.values.sum }, status: :ok
    end

    private

    def organization
      @organization ||= current_user.organizations.find(params[:organization_id])
    end

    def serialize(conversations)
      last = Message.where(conversation_id: conversations.map(&:id))
                    .select("DISTINCT ON (conversation_id) messages.*")
                    .order(:conversation_id, created_at: :desc, id: :desc).index_by(&:conversation_id)
      conversations.map do |conversation|
        ConversationSerializer.call(conversation, side: :coach, unread_count: unread.fetch(conversation.id, 0),
                                                  last_message: last[conversation.id])
      end
    end

    # { conversation_id => unread messages of the clients for the coach side }
    def unread
      @unread ||= Message.joins(conversation: :coach_client)
                         .where(conversations: { id: policy_scope(Conversation).select(:id) },
                                coach_clients: { organization_id: organization.id })
                         .where("messages.sender_id = coach_clients.client_id")
                         .where("conversations.coach_read_at IS NULL OR messages.created_at > conversations.coach_read_at")
                         .group("messages.conversation_id").count
    end
  end
end
