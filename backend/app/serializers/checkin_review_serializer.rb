# frozen_string_literal: true

# The review as the athlete sees it (NUTRI-061, docs/03-api → /checkins):
# never the engine's proposal, only the status and what the coach decided.
# nil for a solo athlete and when the review's link is no longer active.
class CheckinReviewSerializer
  def self.call(review)
    return nil unless review&.coach_client&.active?

    decided = CheckinReview::DECIDED_STATUSES.include?(review.status)
    changed = review.applied? || review.modified?
    adjustment = review.checkin.adjustment if changed

    {
      status: review.status,
      comment: (review.comment if decided),
      delta_kcal: (adjustment&.delta_kcal || 0 if changed),
      delta_volume: (adjustment&.delta_volume || 0.0 if changed),
      notes: (review.notes if review.applied?),
      decided_at: (review.decided_at&.iso8601 if decided)
    }
  end
end
