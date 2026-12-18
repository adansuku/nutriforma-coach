# frozen_string_literal: true

module Backoffice
  module Panel
    # The coach side's message inbox (NUTRI-060), over ConversationInboxQuery:
    #   GET /admin/panel/messages   conversations with messages, newest first,
    #                               with their unread count
    # Everyone who reads client data sees it (assistants too, read-only).
    class MessagesController < BaseController
      def index
        authorize current_organization, :index?, policy_class: ConversationPolicy
        query = ConversationInboxQuery.new(conversations: policy_scope(Conversation), organization: current_organization)
        @rows = query.rows
        @last_messages = query.last_messages
        @unread = query.unread
      end
    end
  end
end
