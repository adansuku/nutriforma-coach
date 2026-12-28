# frozen_string_literal: true

# The 1:1 conversation of a coach link (NUTRI-060): one per CoachClient, kept
# as history when the link is archived (then read-only). Read state is a
# timestamp per side (`coach_read_at`, `client_read_at`); a message is unread
# for a side when the other side wrote it after that stamp. The "client side"
# is the link's client; everyone else (owner, coach, assistant) is the
# "coach side" and shares one stamp.
# See docs/02-datos/esquema-bd.md → CONVERSATION.
class Conversation < ApplicationRecord
  SIDES = %i[coach client].freeze
  # Suggested polling interval for the clients (provisional).
  POLL_INTERVAL_SECONDS = 15

  belongs_to :coach_client
  has_many :messages, -> { order(:created_at, :id) }, dependent: :delete_all, inverse_of: :conversation

  # The conversation of a link. Created on first use while the link is
  # active; for an archived link, an unsaved empty one when there was none.
  def self.for_link(link)
    existing = find_by(coach_client_id: link.id)
    return existing if existing
    return new(coach_client: link) unless link.active?

    create_or_find_by!(coach_client_id: link.id)
  end

  def side_of(user)
    coach_client.client_id == user.id ? :client : :coach
  end

  def recipient_of(side)
    side == :client ? coach_client.coach : coach_client.client
  end

  def read_at(side)
    side == :client ? client_read_at : coach_read_at
  end

  # Messages the `side` has not read: written by the other side after its stamp.
  def unread_messages(side)
    return Message.none unless persisted?

    scope = side == :client ? messages.where.not(sender_id: coach_client.client_id) : messages.where(sender_id: coach_client.client_id)
    stamp = read_at(side)
    stamp ? scope.where("messages.created_at > ?", stamp) : scope
  end

  def unread_count(side)
    unread_messages(side).count
  end
end
