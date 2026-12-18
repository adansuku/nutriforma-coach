# frozen_string_literal: true

module Backoffice
  module Panel
    # Display helpers of the coach panel's messages (NUTRI-060). Texts come
    # from backoffice.panel.messages; the anchor of a message (session or
    # meal) is MessageSerializer's, the same as the API shows the app.
    module MessagesHelper
      SCOPE = "backoffice.panel.messages"

      # {type:, id:, date:, title:} of the session or meal a message comments,
      # nil when it has none (or it was deleted since).
      def panel_message_anchor(message)
        MessageSerializer.anchor(message)
      end

      # «Sesión · Fuerza A · 17 de diciembre de 2026»
      def panel_anchor_label(anchor)
        [ t("#{SCOPE}.anchor.#{anchor[:type]}"), anchor[:title],
         (panel_date(Date.iso8601(anchor[:date])) if anchor[:date]) ].compact.join(t("backoffice.panel.common.separator"))
      end

      # The day of the anchor in the client's calendar, when the user reads it.
      def panel_anchor_calendar_path(link, anchor)
        return unless anchor[:date] && panel_calendar_readable?(link)

        backoffice_panel_client_calendar_path(link, date: anchor[:date], anchor: "#{anchor[:type]}_#{anchor[:id]}")
      end

      # Whether the user may write to the client, for the «Comentar» actions:
      # an active link, not staff in support mode (a message needs a sender).
      def panel_can_comment?(link)
        return false if support_mode? || !link.active? || link.client_id.blank?

        ConversationPolicy.new(panel_actor, Conversation.new(coach_client: link)).write?
      end

      # «Comentar» of a calendar card: the thread with the card as anchor.
      def panel_comment_path(link, type, record)
        backoffice_panel_client_conversation_path(link, "#{type}_id": record.id)
      end

      # Whether the client's file links to the conversation.
      def panel_messages_readable?(link)
        (link.active? || link.archived?) && link.client_id.present? &&
          ConversationPolicy.new(panel_actor, Conversation.new(coach_client: link)).show?
      end

      def panel_unread_for(link)
        Conversation.find_by(coach_client_id: link.id)&.unread_count(:coach).to_i
      end

      # «17 de diciembre de 2026, 18:30»
      def panel_message_time(time)
        t("#{SCOPE}.time", date: panel_date(time), time: l(time, format: "%H:%M"))
      end

      def panel_message_author(message, link)
        return t("#{SCOPE}.from_client") if message.sender_id == link.client_id

        message.sender.name.presence || message.sender.email
      end
    end
  end
end
