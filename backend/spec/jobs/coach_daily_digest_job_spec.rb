# frozen_string_literal: true

require "rails_helper"

RSpec.describe CoachDailyDigestJob do
  include ActiveJob::TestHelper

  let(:coach) { create(:user, :coach) }

  def digest_jobs
    enqueued_jobs.select { |job| job["job_class"] == "NoticeMailer::DeliveryJob" }
  end

  it "emails the coach their unread coach notices of the last 24 hours" do
    create(:notice, user: coach, kind: "checkin_received", payload: { client_name: "Marta" }, created_at: 2.hours.ago)
    create(:notice, user: coach, kind: "client_inactive", payload: { client_name: "Pablo", days: 5 }, created_at: 20.hours.ago)

    described_class.perform_now

    expect(digest_jobs.size).to eq(1)
    perform_enqueued_jobs(only: NoticeMailer::DeliveryJob)
    mail = ActionMailer::Base.deliveries.last
    expect(mail.to).to eq([ coach.email ])
    expect(mail.html_part.body.to_s).to include("Marta", "Pablo")
  end

  it "skips read, old and athlete notices" do
    create(:notice, user: coach, kind: "checkin_received", read_at: Time.current)
    create(:notice, user: coach, kind: "checkin_received", created_at: 2.days.ago)
    create(:notice, user: coach, kind: "plan_generated")

    described_class.perform_now

    expect(digest_jobs).to be_empty
  end

  it "skips an athlete with an unread kind shared with coaches" do
    create(:notice, kind: "message_new")

    described_class.perform_now

    expect(digest_jobs).to be_empty
  end

  it "skips a coach who turned the digest off" do
    create(:notice, user: coach, kind: "checkin_received")
    create(:notification_preference, user: coach, kind: "daily_digest", channel: "email", enabled: false)

    described_class.perform_now

    expect(digest_jobs).to be_empty
  end

  it "sends one email per coach" do
    other = create(:user, :coach)
    [ coach, other ].each { |user| create(:notice, user: user, kind: "checkin_received") }

    described_class.perform_now

    expect(digest_jobs.size).to eq(2)
  end
end
