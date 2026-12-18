# frozen_string_literal: true

# A client's sessions and meals between two dates (NUTRI-048), for the
# coach's calendar: from all their plans (an item's date is its plan's
# starts_on + day - 1), with exercises and recipes preloaded, plus which
# ones the client completed and whether an operation can be undone.
#   sessions / meals → records with `on_date`, ordered by position
#   completed        → Set of completed item ids
class ClientCalendarQuery
  attr_reader :client, :from, :to

  def initialize(organization:, client:, from:, to:)
    @organization = organization
    @client = client
    @from = from
    @to = to
  end

  def sessions
    @sessions ||= Calendar::DatedItems.sessions_between(@client, @from, @to).preload(session_exercises: :exercise).to_a
  end

  def meals
    @meals ||= Calendar::DatedItems.meals_between(@client, @from, @to).preload(:recipe).to_a
  end

  def completed
    @completed ||= Completion.where(user_id: @client.id, kind: %w[session meal],
                                    entity_id: sessions.map(&:id) + meals.map(&:id)).pluck(:entity_id).to_set
  end

  # { session_id => SessionFeedback } of the sessions (NUTRI-054).
  def feedbacks
    @feedbacks ||= SessionFeedback.by_session(@client.id, sessions.map(&:id))
  end

  def undo_available?
    CalendarOperation.where(organization: @organization, client: @client).not_undone.exists?
  end
end
