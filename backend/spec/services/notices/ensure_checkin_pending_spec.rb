# frozen_string_literal: true

require "rails_helper"

RSpec.describe Notices::EnsureCheckinPending do
  let(:user) { create(:user) }
  let(:now) { Time.zone.local(2026, 3, 20, 10) }

  def run
    described_class.new(user, now: now).call
  end

  it "does nothing without a profile" do
    expect { run }.not_to change(Notice, :count)
  end

  context "with a profile" do
    let!(:profile) { create(:profile, user: user) }

    it "does nothing while the profile is less than a week old and has no check-in" do
      profile.update_columns(created_at: now - 2.days)

      expect { run }.not_to change(Notice, :count)
    end

    it "notices week 1 once the profile is a week old with no check-in" do
      profile.update_columns(created_at: now - 8.days)

      run
      expect(user.notices.last).to have_attributes(kind: "checkin_pending", payload: { "week" => 1 },
                                                   dedupe_key: "checkin_pending:1")
    end

    it "notices the next week a week after the last check-in, once" do
      create(:checkin, user: user, week: 3, created_at: now - 8.days)

      expect { 2.times { run } }.to change(Notice, :count).by(1)
      expect(user.notices.last.payload).to eq("week" => 4)
    end

    it "does nothing right after a check-in" do
      create(:checkin, user: user, week: 3, created_at: now - 1.day)

      expect { run }.not_to change(Notice, :count)
    end
  end
end
