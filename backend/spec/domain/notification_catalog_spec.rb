# frozen_string_literal: true

require "rails_helper"

RSpec.describe NotificationCatalog do
  it "knows athlete and coach kinds, plus the digest for coaches" do
    expect(described_class.athlete_kinds).to include("plan_assigned", "plan_updated", "coach_comment", "checkin_pending")
    expect(described_class.coach_kinds).to include("checkin_received", "session_completed", "session_skipped",
                                                    "injury_reported", "client_inactive", "invitation_accepted",
                                                    "daily_digest")
  end

  it "defaults in-app on, push off everywhere" do
    described_class::ALL_KINDS.each do |kind|
      expect(described_class.default(kind, "push")).to be(false)
    end
    expect(described_class.default("checkin_received", "in_app")).to be(true)
    expect(described_class.default("daily_digest", "in_app")).to be(false)
  end

  it "defaults email on for coach kinds and a few athlete kinds only" do
    expect(described_class.default("checkin_received", "email")).to be(true)
    expect(described_class.default("daily_digest", "email")).to be(true)
    expect(described_class.default("plan_assigned", "email")).to be(true)
    expect(described_class.default("coach_comment", "email")).to be(true)
    expect(described_class.default("plan_generated", "email")).to be(false)
    expect(described_class.default("checkin_processed", "email")).to be(false)
  end

  it "keeps the notice of a ready PDF in the panel unless the coach asks for the email (NUTRI-039)" do
    expect(described_class.coach_kinds).to include("plan_export_ready")
    expect(described_class.athlete_kinds).not_to include("plan_export_ready")
    expect(described_class.default("plan_export_ready", "in_app")).to be(true)
    expect(described_class.default("plan_export_ready", "email")).to be(false)
  end

  it "validates kinds and channels" do
    expect(described_class.kind?("checkin_received")).to be(true)
    expect(described_class.kind?("bogus")).to be(false)
    expect(described_class.channel?("email")).to be(true)
    expect(described_class.channel?("sms")).to be(false)
  end
end
