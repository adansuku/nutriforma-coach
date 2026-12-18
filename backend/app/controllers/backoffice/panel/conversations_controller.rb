# frozen_string_literal: true

module Backoffice
  module Panel
    # A client's conversation in the coach panel (NUTRI-060), over
    # Conversation / Messages::Send / Messages::MarkRead:
    #   GET  /admin/panel/clients/:client_id/conversation  the thread and the composer;
    #        ?session_id= / ?meal_id= pre-fill the anchor («Comentar» of the
    #        calendar); ?fragment=1 is the thread only (polling)
    #   POST /admin/panel/clients/:client_id/conversation  send a message
    # Scope first (a link of another organization or out of reach is 404),
    # then ConversationPolicy: an assistant reads but never writes (403).
    # Staff in support mode read only: a message needs a real sender.
    class ConversationsController < BaseController
      THREAD_LIMIT = 50
      ANCHOR_PARAMS = %i[session_id meal_id].freeze

      helper_method :link, :conversation, :can_write, :thread_messages

      def show
        authorize conversation, :show?
        mark_read
        return render(partial: "backoffice/panel/conversations/thread", layout: false) if params[:fragment].present?

        @draft_anchor = draft_anchor
      end

      def create
        authorize conversation, :write?
        return forbidden if support_mode?

        Messages::Send.new(conversation: conversation, sender: current_coach, body: text(:body),
                           image_url: text(:image_url), session_id: text(:session_id), meal_id: text(:meal_id)).call
        redirect_to backoffice_panel_client_conversation_path(link), status: :see_other
      rescue ActiveRecord::RecordInvalid => e
        @error = e.record.errors.full_messages.to_sentence
        @draft_anchor = draft_anchor
        render :show, status: :unprocessable_content
      end

      private

      # An invitation without client yet has no conversation (404, as the API).
      def link
        @link ||= policy_scope(current_organization.coach_clients).where(status: %w[active archived])
                                                                  .includes(:client, :coach).find(params[:client_id])
      end

      def conversation
        @conversation ||= Conversation.for_link(link)
      end

      # Whoever may write sees the composer (never staff in support mode).
      def can_write
        @can_write ||= !support_mode? && ConversationPolicy.new(panel_actor, conversation).write?
      end

      # Viewing the thread reads it, for those who may mark it (not an assistant).
      def mark_read
        return unless !support_mode? && conversation.persisted? && ConversationPolicy.new(panel_actor, conversation).read?
        return if conversation.unread_count(:coach).zero?

        Messages::MarkRead.new(conversation: conversation, user: current_coach).call
      end

      # The latest messages, oldest first.
      def thread_messages
        @thread_messages ||= if conversation.persisted?
          conversation.messages.for_thread.reorder(created_at: :desc, id: :desc).limit(THREAD_LIMIT).to_a.reverse
        else
          []
        end
      end

      # The unsaved message that carries the anchor being commented, when it
      # is one of the client's own sessions / meals (anything else is ignored).
      def draft_anchor
        client_id = link.client_id
        return unless client_id

        if text(:session_id)
          session = Session.joins(:training_plan).where(training_plans: { user_id: client_id }).find_by(id: text(:session_id))
          Message.new(session: session) if session
        elsif text(:meal_id)
          meal = Meal.joins(:nutrition_plan).where(nutrition_plans: { user_id: client_id }).find_by(id: text(:meal_id))
          Message.new(meal: meal) if meal
        end
      end

      # A text parameter; anything else (malformed form) counts as blank.
      def text(name)
        params[name] if params[name].is_a?(String)
      end
    end
  end
end
