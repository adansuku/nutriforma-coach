# frozen_string_literal: true

# The coach's check-in inbox (NUTRI-061) over the given coach links (pass the
# ones in reach and of the current organization; only active ones count):
#   pending       → proposed reviews, the longest waiting first
#   recent        → applied / modified / discarded, latest decision first
#   pending_count → for the nav badge
class CheckinInboxQuery
  RECENT_LIMIT = 20

  def initialize(coach_links:)
    @coach_links = coach_links
  end

  def pending
    reviews.proposed.order(:created_at, :id)
  end

  def recent(limit: RECENT_LIMIT)
    reviews.decided.order(decided_at: :desc, id: :desc).limit(limit)
  end

  def pending_count
    in_links.proposed.count
  end

  private

  def reviews
    in_links.includes(:decided_by, coach_client: :client, checkin: %i[user adjustment])
  end

  def in_links
    CheckinReview.where(coach_client_id: @coach_links.merge(CoachClient.active).reselect(:id))
  end
end
