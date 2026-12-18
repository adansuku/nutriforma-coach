# frozen_string_literal: true

module Messages
  # Sends a message in a conversation (NUTRI-060). Who may call it is decided
  # by ConversationPolicy#write?. The anchors (`session_id` / `meal_id`, at
  # most one) must belong to the client's own plans. Raises
  # ActiveRecord::RecordInvalid (→ 422, i18n'd) for a blank or too long body, a
  # non-https `image_url`, a foreign anchor or an inactive link.
  #
  # Emits `message_new` to the other side (Notify): the client for a coach-side
  # sender, the link's coach for the client. One unread notice per conversation:
  # the dedupe key carries the recipient's read stamp, so it renews after a read.
  # → the Message.
  class Send
    def initialize(conversation:, sender:, body:, image_url: nil, session_id: nil, meal_id: nil)
      @conversation = conversation
      @sender = sender
      @body = body.to_s.strip
      @image_url = image_url.presence
      @session_id = session_id.presence
      @meal_id = meal_id.presence
    end

    def call
      link = @conversation.coach_client
      message = Message.new(conversation: @conversation, sender: @sender, body: @body, image_url: @image_url)
      message.errors.add(:base, :link_inactive) unless link.active?
      message.session = find_anchor(Session.joins(:training_plan), "training_plans", @session_id, message, :session)
      message.meal = find_anchor(Meal.joins(:nutrition_plan), "nutrition_plans", @meal_id, message, :meal)
      raise ActiveRecord::RecordInvalid, message if message.errors.any? || !message.valid?

      Message.transaction do
        @conversation.lock!
        message.save!
        @conversation.update!(last_message_at: message.created_at)
      end
      notify(message)
      message
    end

    private

    # The anchor must belong to the client's own plans.
    def find_anchor(relation, table, id, message, name)
      return unless id

      found = relation.where(table => { user_id: @conversation.coach_client.client_id }).find_by(id: id)
      message.errors.add(:"#{name}_id", :anchor_not_found) unless found
      found
    end

    def notify(message)
      side = @conversation.side_of(@sender)
      recipient_side = side == :client ? :coach : :client
      stamp = @conversation.read_at(recipient_side)
      Notify.call(user: @conversation.recipient_of(side), kind: "message_new", payload: payload(side, message),
                  dedupe_key: "message_new:#{@conversation.id}:#{stamp.to_f}")
    end

    def payload(side, message)
      link = @conversation.coach_client
      base = { conversation_id: @conversation.id, message_id: message.id, coach_client_id: link.id }
      if side == :client
        client = link.client
        base.merge(client_id: client.id, client_name: client.name.presence || client.email)
      else
        coach = link.coach
        base.merge(coach_id: coach.id, coach_name: coach.name.presence || coach.email,
                   session_id: message.session_id, meal_id: message.meal_id)
      end
    end
  end
end
