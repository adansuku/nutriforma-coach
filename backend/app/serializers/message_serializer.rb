# frozen_string_literal: true

# A message of a conversation (NUTRI-060, docs/03-api → §15). `from` is the
# side of the sender, `mine` whether `viewer` wrote it, `anchor` the session
# or meal it comments (type, id, date, title), nil when none or deleted.
class MessageSerializer
  def self.call(message, viewer:)
    link = message.conversation.coach_client
    sender = message.sender
    { id: message.id, conversation_id: message.conversation_id,
      from: sender.id == link.client_id ? "client" : "coach", mine: sender.id == viewer.id,
      sender: { id: sender.id, name: sender.name.presence || sender.email },
      body: message.body, image_url: message.image_url,
      session_id: message.session_id, meal_id: message.meal_id, anchor: anchor(message),
      created_at: message.created_at.iso8601(6) }
  end

  def self.anchor(message)
    if message.session
      session = message.session
      { type: "session", id: session.id, date: date_of(session.training_plan, session.day),
        title: session.name.presence || I18n.t("conversations.anchor.session") }
    elsif message.meal
      meal = message.meal
      { type: "meal", id: meal.id, date: date_of(meal.nutrition_plan, meal.day),
        title: meal.recipe&.name.presence || I18n.t("conversations.anchor.meal") }
    end
  end

  def self.date_of(plan, day)
    plan.starts_on && day && (plan.starts_on + (day - 1)).iso8601
  end
  private_class_method :date_of
end
