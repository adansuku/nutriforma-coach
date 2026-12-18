# frozen_string_literal: true

require "rails_helper"

RSpec.describe ClientInactivityJob do
  let(:link) { create(:coach_client, :active, accepted_at: 10.days.ago) }
  let(:coach) { link.coach }

  it "notices client_inactive to the coach after 5 days without activity" do
    link

    described_class.perform_now

    notice = coach.notices.sole
    expect(notice.kind).to eq("client_inactive")
    expect(notice.payload).to include("client_id" => link.client_id, "days" => 10)
  end

  it "does not repeat for the same inactivity episode" do
    link

    2.times { described_class.perform_now }

    expect(coach.notices.count).to eq(1)
  end

  it "ignores a client with recent activity (check-in, feedback or completion)" do
    link
    create(:checkin, user: link.client, created_at: 1.day.ago)

    described_class.perform_now

    expect(coach.notices).to be_empty
  end

  it "ignores a recently linked client and archived or invited links" do
    other = create(:user, :coach)
    create(:coach_client, :active, accepted_at: 1.day.ago, coach: other)
    create(:coach_client, :archived, coach: other)
    create(:coach_client, coach: other)

    described_class.perform_now

    expect(other.notices).to be_empty
  end

  it "counts a completed item as activity" do
    link
    plan = create(:training_plan, user: link.client)
    session = create(:session, training_plan: plan)
    ToggleCompletion.new(link.client, record: session, completed: true).call

    described_class.perform_now

    expect(coach.notices).to be_empty
  end
end
