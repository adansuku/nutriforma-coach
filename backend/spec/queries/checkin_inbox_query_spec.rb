# frozen_string_literal: true

require "rails_helper"

RSpec.describe CheckinInboxQuery do
  it "lists pending oldest first and recent decisions newest first, within the given links" do
    organization = create(:organization)
    first, second, third = Array.new(3) { coached_link(engine_plans: true, organization: organization) }
    older = pending_review(first)
    newer = pending_review(second)
    older.update!(created_at: 2.days.ago)
    decided = pending_review(third)
    decided.update!(status: "applied", decided_at: Time.current)
    pending_review(third, week: 2).update!(status: "superseded")
    pending_review(coached_link(engine_plans: true))

    query = described_class.new(coach_links: CoachClient.where(organization: organization))

    expect(query.pending.to_a).to eq([ older, newer ])
    expect(query.recent.to_a).to eq([ decided ])
    expect(query.pending_count).to eq(2)
  end
end
