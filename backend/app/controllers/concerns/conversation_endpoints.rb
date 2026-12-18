# frozen_string_literal: true

# The four conversation actions of a coach link (NUTRI-060), shared by the
# client's endpoints (/v1/conversation) and the coach's
# (/v1/organizations/:id/clients/:id/conversation). The including controller
# defines `link` (scoped first: out of reach is a 404) and runs
# verify_authorized.
module ConversationEndpoints
  extend ActiveSupport::Concern

  DEFAULT_LIMIT = 50
  MAX_LIMIT = 100

  included do
    wrap_parameters :message, include: %i[body image_url session_id meal_id]
  end

  def show
    authorize conversation, :show?
    render json: serialized_conversation, status: :ok
  end

  # ?after=<iso8601> returns the newer messages, oldest first (polling);
  # without it, the latest `limit` ones (default 50, max 100), oldest first.
  def messages
    authorize conversation, :show?
    after = parse_after
    rows = after ? newer_than(after) : latest
    render json: { messages: rows.map { |message| MessageSerializer.call(message, viewer: current_user) },
                   unread_count: conversation.unread_count(side), read_only: !link.active?,
                   poll_interval_seconds: Conversation::POLL_INTERVAL_SECONDS }, status: :ok
  rescue ArgumentError
    render json: { error: I18n.t("errors.conversations.invalid_after") }, status: :unprocessable_content
  end

  def create_message
    authorize conversation, :write?
    permitted = message_params
    message = Messages::Send.new(conversation: conversation, sender: current_user, body: permitted[:body],
                                 image_url: permitted[:image_url], session_id: permitted[:session_id],
                                 meal_id: permitted[:meal_id]).call
    render json: MessageSerializer.call(message, viewer: current_user), status: :created
  end

  def read
    authorize conversation, :read?
    Messages::MarkRead.new(conversation: conversation, user: current_user).call
    render json: { unread_count: 0, read_at: conversation.reload.read_at(side).iso8601(6) }, status: :ok
  end

  private

  def conversation
    @conversation ||= Conversation.for_link(link)
  end

  def side
    conversation.side_of(current_user)
  end

  def serialized_conversation
    ConversationSerializer.call(conversation, side: side)
  end

  def parse_after
    value = params[:after].presence
    value && Time.iso8601(value.to_s)
  end

  def thread
    conversation.messages.includes(:sender, :session, :meal, conversation: :coach_client)
  end

  def newer_than(time)
    thread.where("messages.created_at > ?", time).limit(MAX_LIMIT)
  end

  def latest
    limit = params[:limit].to_i.clamp(1, MAX_LIMIT) if params[:limit].present?
    thread.reorder(created_at: :desc, id: :desc).limit(limit || DEFAULT_LIMIT).to_a.reverse
  end

  # Flat or wrapped body; anything that isn't an object counts as empty.
  def message_params
    value = params[:message]
    source = value.is_a?(ActionController::Parameters) ? value : params
    source.permit(:body, :image_url, :session_id, :meal_id)
  end
end
